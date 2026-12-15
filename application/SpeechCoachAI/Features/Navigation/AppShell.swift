import SwiftUI
import UIKit

enum AppDestination: String, CaseIterable, Identifiable {
    case today, vocabulary, learn, speechLab, progress
    var id: String { rawValue }
    var title: String {
        switch self { case .today: "Today"; case .vocabulary: "Lexicon"; case .learn: "Lesson"; case .speechLab: "Lab"; case .progress: "Progress" }
    }
    var symbol: String {
        switch self { case .today: "sun.max"; case .vocabulary: "square.stack"; case .learn: "book"; case .speechLab: "waveform"; case .progress: "chart.bar" }
    }
}

private struct RecordingPresentation: Identifiable {
    var context: PracticeSessionContext
    var id: UUID { context.id }
}

struct AppShell: View {
    @Environment(\.scenePhase) private var rewardScene
    @Bindable var storage: LearnerStorageController
    @State private var destination: AppDestination = .today
    @State private var showSettings = false
    @State private var recordingPresentation: RecordingPresentation?
    @State private var practiceContext: PracticeSessionContext?
    /// Areas of the practice screens that are open; while non-empty the bottom tab bar is hidden.
    @State private var openPracticeAreas: [PracticeArea] = []

    /// Applies music, sound effect and haptic choices (on by default since 2026-10-30; off in UI tests with fixtures).
    private func configureSound() {
        guard let repository = storage.repository else { return }
        #if DEBUG
        if SpeakingEnvironment.fixtureID != nil { return }
        #endif
        try? repository.applySoundDefaultsOnce()
        if let ledger = try? repository.rewardLedger() { SoundCenter.shared.configure(ledger.settings) }
    }

    var body: some View {
        ZStack {
            // Sheets stay on this unchanging anchor. Attaching them to the
            // tab/sidebar switch dismisses an active take when rotation
            // changes the horizontal size class.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .sheet(item: $recordingPresentation, onDismiss: {
                    practiceContext = PracticeSessionContext(defaults: storage.preferences)
                }) { presentation in
                    RecordingView(storage: storage, context: presentation.context)
                        .presentationDetents([.large])
                }
                .sheet(isPresented: $showSettings) {
                    NavigationStack { SettingsView(storage: storage) }
                        .environment(\.kitTheme, KitTheme(storage.preferences.background))
                        .tint(KitTheme(storage.preferences.background).accent)
                        .preferredColorScheme(storage.preferences.appearance.colorScheme)
                        .presentationDetents([.large])
                }

            // Rebuilt when the theme changes so every `Kit` colour resolves against the new theme.
            adaptiveNavigation
                .id(storage.preferences.background)
                .environment(\.kitTheme, KitTheme(storage.preferences.background))
                .tint(KitTheme(storage.preferences.background).accent)
                .preferredColorScheme(storage.preferences.appearance.colorScheme)
        }
        // Every sheet and cover below inherits the theme, including the recording sheet on the anchor.
        .environment(\.kitTheme, KitTheme(storage.preferences.background))
        .modifier(CelebrationOverlay(storage: storage, install: CurriculumCatalogLoader.bundled))
        .onChange(of: rewardScene) { _, phase in
            storage.rewardEngagement.setActive(phase == .active)
            SoundCenter.shared.setAppActive(phase == .active)
        }
        .onAppear(perform: configureSound)
        .onChange(of: storage.repository != nil) { _, _ in configureSound() }
        .onReceive(NotificationCenter.default.publisher(for: .rewardLedgerChanged)) { _ in configureSound() }
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// iPhone: the system tab bar. iPad: a floating glass bar at the bottom that looks like the iPhone's. Both sit on
    /// one `TabView`, so rotating keeps the selected tab and every open screen.
    private var adaptiveNavigation: some View {
        TabView(selection: $destination) {
            ForEach(AppDestination.allCases) { item in
                navigationContent(item)
                    .tabItem { Label(item.title, systemImage: item.symbol) }
                    .tag(item)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isPad && openPracticeAreas.isEmpty { FloatingTabBar(selection: $destination) }
        }
        .onPreferenceChange(PracticeAreaKey.self) { openPracticeAreas = $0; storage.practice.areaChanged($0.first) }
    }

    private func navigationContent(_ item: AppDestination) -> some View {
        NavigationStack {
            Group {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if storage.hasStorageFailure {
                                AvailabilityCard(title: "Local data unavailable", detail: "Unlock your device and try again. Your existing data has been kept.", symbol: "exclamationmark.triangle")
                                    .accessibilityIdentifier("storage.unavailable")
                                Button("Try Again") { storage.open() }.buttonStyle(KitPrimaryButtonStyle())
                            }
                            switch item {
                            case .today: TodayView(storage: storage, install: CurriculumCatalogLoader.bundled, openSpeaking: openLessonSpeaking)
                            case .learn: LearnContent(storage: storage, install: CurriculumCatalogLoader.bundled, openSpeaking: openLessonSpeaking)
                            case .vocabulary: LexiconHome(storage: storage)
                            case .speechLab: SpeechLabContent(storage: storage, context: $practiceContext)
                            case .progress:
                                ProgressOverview(storage: storage, install: CurriculumCatalogLoader.bundled)
                            }
                        }
                        .frame(maxWidth: 760, alignment: .leading)
                        .padding(20)
                        .frame(maxWidth: .infinity)
                    }
            }
            .background(Kit.canvas(storage.preferences.background))
            .foregroundStyle(Kit.ink)
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(isPad ? .inline : .large)
            .toolbar(isPad || !openPracticeAreas.isEmpty ? .hidden : .automatic, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "person.crop.circle") }
                        .accessibilityLabel("Profile and settings")
                        .accessibilityIdentifier("settings.open")
                }
            }
            .accessibilityIdentifier("screen.\(item.rawValue)")
        }
    }

    private func openLessonSpeaking(_ lesson: ResolvedLesson, journeyID: UUID) {
        guard let journey = try? storage.repository?.lessonJourneys(lessonID: lesson.id).first(where: { $0.id == journeyID }),
              let context = try? LessonSpeakingLink.context(lesson: lesson, journey: journey, defaults: storage.preferences)
        else { return }
        practiceContext = context
        recordingPresentation = RecordingPresentation(context: context)
    }

}

private struct LearnContent: View {
    var storage: LearnerStorageController
    var install: CurriculumInstall
    var openSpeaking: (ResolvedLesson, UUID) -> Void
    @SceneStorage("learn.mode") private var mode = "course"
    @State private var level = "A1"

    var body: some View {
        Text("Build your English.").foregroundStyle(Kit.secondary).lineLimit(1).minimumScaleFactor(0.7)
        Picker("Lesson mode", selection: $mode) {
            Text("Course").tag("course")
            Text("Coaches").tag("coaches")
        }.pickerStyle(.segmented).accessibilityIdentifier("learn.mode")
        if mode == "coaches" {
            CoachCatalogView(storage: storage, install: install, onSpeak: openSpeaking)
        } else {
            CourseCatalogView(storage: storage, install: install, onSpeak: openSpeaking, level: $level)
        }
    }
}

struct SpeechLabContent: View {
    var storage: LearnerStorageController
    @Binding var context: PracticeSessionContext?
    @State private var feedbackAvailable = false
    @State private var watchedCount = 0
    private var talkClient: (any TalkStreaming)? {
        #if DEBUG
        if TalkFixtureClient.enabled { return TalkFixtureClient() }
        #endif
        return TalkStreamingClient.local()
    }
    var body: some View {
        Text("Talk, test and watch.").foregroundStyle(Kit.secondary).lineLimit(1).minimumScaleFactor(0.7)
        SectionHeader(title: "Practice")
        AISetupLink(isReady: { talkClient != nil }) {
            if let client = talkClient { TalkView(storage: storage, client: client) }
        } label: {
            KitCard { KitContentRow(symbol: "bubble.left.and.bubble.right", title: "Talk", detail: "Speak with an AI partner", showsChevron: true) }
        }.buttonStyle(.kitCard).accessibilityIdentifier("speech.talk")
        NavigationLink { LabTimedTestsView(storage: storage) } label: {
            KitCard { KitContentRow(symbol: "timer", title: "Timed tests", detail: "Writing, reading and analogies", showsChevron: true) }
        }.buttonStyle(.kitCard).accessibilityIdentifier("speech.timedTests")
        SectionHeader(title: "Watch")
        NavigationLink { LabVideosView(storage: storage) } label: {
            KitCard { KitContentRow(symbol: "play.rectangle", title: "Videos", detail: videosDetail, showsChevron: true) }
        }.buttonStyle(.kitCard).accessibilityIdentifier("speech.videos")
        SectionHeader(title: "Settings")
        NavigationLink { VoiceSettingsView(storage: storage) } label: {
            KitCard { KitContentRow(symbol: "speaker.wave.2", title: "Voice", detail: "How the app reads aloud", showsChevron: true) }
        }.buttonStyle(.kitCard).accessibilityIdentifier("speech.voice")
        if feedbackAvailable {
            NavigationLink { LabFeedbackHistoryView(storage: storage) } label: {
                KitCard { KitContentRow(symbol: "clock.arrow.circlepath", title: "Feedback history", detail: "Your past AI feedback", showsChevron: true) }
            }.buttonStyle(.kitCard).accessibilityIdentifier("speech.feedbackHistory")
        }
        Color.clear.frame(height: 0)
            .onAppear {
                feedbackAvailable = ((try? storage.repository?.labFeedbackHistory()) ?? []).isEmpty == false
                watchedCount = LabVideoCatalog.watchedCount((try? storage.repository?.labExtras().watched) ?? [:])
                SpeechSynthesizer.shared.settings = storage.preferences.voiceSettings ?? VoiceSettings()
            }
    }

    private var videosDetail: String { "\(watchedCount) of \(LabVideoCatalog.all.count) watched" }
}

/// The iPad bottom bar: the iPhone tab bar's look (floating capsule of Liquid Glass, filled symbol, tinted pill on the
/// selected tab), centred and no wider than a phone-sized bar.
private struct FloatingTabBar: View {
    @Binding var selection: AppDestination
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .caption2) private var symbolSize = 22.0

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppDestination.allCases) { item in
                let selected = selection == item
                Button { selection = item } label: {
                    // Labels scale with text size. At accessibility sizes they no longer fit five across, so the bar shows
                    // symbols only and a long press shows the large label (the Large Content Viewer, as the system bar does).
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol).symbolVariant(selected ? .fill : .none)
                            .font(.system(size: min(symbolSize, 30))).frame(height: min(symbolSize, 30) + 4)
                        if !textSize.isAccessibilitySize {
                            Text(item.title).font(.caption2.weight(.medium)).lineLimit(1)
                        }
                    }
                    .foregroundStyle(selected ? Kit.accent : Kit.ink)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(selected ? Kit.accent.opacity(0.16) : Color.clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityShowsLargeContentViewer { Label(item.title, systemImage: item.symbol) }
                .accessibilityIdentifier("navigation.\(item.rawValue)")
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(6)
        .frame(maxWidth: 560)
        .modifier(GlassCapsule())
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
    }
}

private struct GlassCapsule: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.08)))
        }
    }
}
