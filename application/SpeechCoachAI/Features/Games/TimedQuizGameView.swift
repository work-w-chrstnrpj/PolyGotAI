import SwiftUI

/// Timed Quiz (spec #13): 60 seconds to pick the word for each meaning from four choices, up to 30 words. Right or wrong
/// shows at once on the chosen word, then the next meaning follows by itself. When time is up (or all 30 are answered)
/// the game is saved through the game log and the shared results screen lists every word met. Leaving early, or time
/// running out with no answer, saves nothing (ADR-0014, #33).
struct TimedQuizGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var game: TimedQuizGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var startedAt: ContinuousClock.Instant?
    @State private var elapsed: Duration = .zero
    @State private var picked: String?
    @State private var showResults = false
    @State private var message: String?
    private let clock = ContinuousClock()

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .timedQuiz, title: "\(game.score) right",
                                    detail: game.isPerfect ? "Perfect game." : (game.isTimeUp ? "Time is up." : nil),
                                    rows: game.results, storage: storage, bank: bank, onAgain: newGame)
                    .safeAreaInset(edge: .top) {
                        if let message { Text(message).foregroundStyle(Kit.error).padding(.horizontal, 20) }
                    }
            } else if let game, startedAt == nil {
                ready(game)
            } else if let game, let item = game.current {
                play(game, item)
            } else if game != nil {
                Color.clear
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Timed Quiz", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Timed Quiz").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
        .task(id: startedAt) { await runClock() }
        .task(id: game?.outcomes.count) { await nextAfterFeedback() }
    }

    // MARK: Screens

    private func ready(_ game: TimedQuizGame) -> some View {
        ScrollView {
            HeroCard(eyebrow: "Timed Quiz", title: "\(TimedQuizGame.duration.components.seconds) seconds", detail: "Pick the word for each meaning.") {
                Button("Start") { startedAt = clock.now; elapsed = .zero }
                    .buttonStyle(KitPrimaryButtonStyle()).accessibilityIdentifier("quiz.start")
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }

    private func play(_ game: TimedQuizGame, _ item: TimedQuizGame.Item) -> some View {
        let outcome = game.lastOutcome
        let left = game.secondsLeft(at: elapsed)
        return ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.xl) {
                HStack(spacing: Kit.Space.m) {
                    KitProgressBar(value: Double(left) / Double(TimedQuizGame.duration.components.seconds), tint: left <= 10 ? Kit.error : Kit.accent, height: 10)
                    Text(String(format: "%d:%02d", left / 60, left % 60)).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(left <= 10 ? Kit.error : Kit.secondary)
                        .accessibilityLabel("\(left) seconds left")
                        .accessibilityIdentifier("quiz.timer")
                }
                Text("Score \(game.score)").font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    .accessibilityIdentifier("quiz.score")
                KitCard {
                    Text("Meaning").font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    Text(item.meaning).font(.title3).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("quiz.meaning")
                }
                VStack(alignment: .leading, spacing: Kit.Space.m) {
                    ForEach(Array(item.choices.enumerated()), id: \.offset) { index, choice in
                        let mark = outcome == nil ? nil : choice == item.answer ? "Right answer" : choice == picked ? "Your answer" : nil
                        Button(choice) { choose(choice) }
                            .buttonStyle(KitChipStyle(selected: mark == "Right answer"))
                            .overlay(Capsule().stroke(mark == "Your answer" ? Kit.error : .clear, lineWidth: 2))
                            .accessibilityValue(mark ?? "")
                            .accessibilityIdentifier("quiz.choice.\(index)")
                    }
                }
                .disabled(outcome != nil)
                if let outcome {
                    Label(outcome == .right ? "Right." : "The word is “\(item.answer)”.",
                          systemImage: outcome == .right ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.headline).foregroundStyle(outcome == .right ? Kit.success : Kit.error)
                        .accessibilityIdentifier("quiz.feedback")
                }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }

    // MARK: Moves

    private func choose(_ choice: String) {
        guard var current = game, let startedAt, let item = current.current,
              let outcome = current.answer(choice, at: clock.now - startedAt) else { return }
        picked = choice
        game = current
        AccessibilityNotification.Announcement(outcome == .right ? "Right" : "The word is \(item.answer)").post()
    }

    /// After an answer, keeps the outcome on screen briefly, then shows the next meaning (or the results after the 30th).
    /// Tied to the screen, so leaving during the pause cancels it and saves nothing.
    private func nextAfterFeedback() async {
        guard game?.lastOutcome != nil, !showResults else { return }
        try? await Task.sleep(for: voiceOver ? .milliseconds(1500) : .milliseconds(600))
        guard !Task.isCancelled, var latest = game, latest.lastOutcome != nil, !showResults else { return }
        latest.advance()
        picked = nil
        game = latest
        if latest.isFinished { finish(latest) }
    }

    /// Ticks the game clock while a game is running and ends it at 60 seconds.
    private func runClock() async {
        guard let startedAt else { return }
        while !Task.isCancelled, !showResults {
            elapsed = clock.now - startedAt
            if var current = game {
                current.tick(at: elapsed)
                if current.isTimeUp { game = current; finish(current); return }
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    private func finish(_ finished: TimedQuizGame) {
        guard !showResults else { return }
        showResults = true
        guard finished.hasLearnerMove else { return }
        do {
            guard let repository = storage.repository else { throw LearnerStorageError.unavailable }
            try repository.finishGame(finished, id: gameID, epoch: repository.learningDataEpoch())
        } catch { message = "This game could not be saved." }
    }

    private func newGame() {
        let state = (try? storage.repository?.lexiconState()) ?? LexiconState()
        let enrollments = (try? storage.repository?.vocabularyEnrollments()) ?? []
        let rank = storage.levelGate(install: CurriculumCatalogLoader.bundled).unlockedLevels.last ?? "A1"
        var generator = SeededGenerator(seed: UUID().uuidString)
        let picker = WordGamePicker(bank: bank, enrollments: enrollments, rank: rank, hidden: state.hidden)
        let words = picker.words(for: .timedQuiz, count: TimedQuizGame.pickCount, pack: pack, using: &generator)
        game = TimedQuizGame(words: words, bank: bank, using: &generator)
        gameID = UUID(); startedAt = nil; elapsed = .zero; picked = nil; showResults = false; message = nil; loaded = true
    }
}
