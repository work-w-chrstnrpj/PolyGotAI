import SwiftUI

/// Word Relay (spec #13): the Coach plays a word, the learner types or dictates one that starts with its last letter, and so
/// on. 15 seconds a turn; the clock stops while the Coach plays. The game ends on a miss or when the Coach runs out of words,
/// then the results screen shows the chain length and why it ended. Finishing saves a game record; leaving early, or running
/// out of time before adding a word, saves nothing (ADR-0014, #33).
struct WordRelayGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    /// How long the Coach "thinks" before it plays. Its turn is off the learner's clock.
    private static let coachPause: Duration = .milliseconds(700)

    @Environment(\.dismiss) private var dismiss
    @State private var game: WordRelayGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var typed = ""
    @State private var now = Date()
    @State private var message: String?
    @FocusState private var typing: Bool
    private let checker = SpellCheckWordChecker()

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, game.isFinished {
                WordGameResultsView(game: .wordRelay, title: "Chain of \(game.score)",
                                    detail: (game.isPerfect ? "Perfect game. " : "") + (game.ending?.reason ?? ""),
                                    rows: game.results, storage: storage, bank: bank, onAgain: newGame)
                    .safeAreaInset(edge: .top) {
                        if let message { Text(message).foregroundStyle(Kit.error).padding(.horizontal, 20) }
                    }
            } else if let game {
                play(game)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Word Relay", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Word Relay").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
        .task(id: gameID) { await runClock() }
    }

    // MARK: Play

    private func play(_ game: WordRelayGame) -> some View {
        let remaining = game.remaining(at: now)
        let coachTurn = game.turn == .coach
        let letter = game.neededLetter.map { String($0).uppercased() } ?? ""
        return ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.xl) {
                HStack(spacing: Kit.Space.m) {
                    KitProgressBar(value: remaining / WordRelayGame.turnLength, tint: remaining <= 5 ? Kit.error : Kit.accent, height: 10)
                    Text("\(Int(remaining.rounded(.up))) s").font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Kit.secondary)
                        .accessibilityLabel("\(Int(remaining.rounded(.up))) seconds left")
                        .accessibilityIdentifier("relay.timer")
                }
                KitCard {
                    Text(coachTurn ? "You played" : "The Coach played").font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    Text(game.chain.last?.word ?? "").font(.largeTitle.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("relay.lastWord")
                    Text(coachTurn ? "The Coach is thinking." : "Start with \(letter)")
                        .font(.headline).foregroundStyle(coachTurn ? Kit.secondary : Kit.accent)
                        .accessibilityLabel(coachTurn ? "The Coach is thinking." : "Your word starts with \(letter)")
                        .accessibilityIdentifier(coachTurn ? "relay.coachTurn" : "relay.letter")
                }
                VStack(alignment: .leading, spacing: Kit.Space.m) {
                    TextField("Type a word", text: $typed)
                        .textFieldStyle(KitFieldStyle())
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.go).focused($typing)
                        .onSubmit(submit)
                        .accessibilityIdentifier("relay.field")
                        .dictation($typed)
                    Button("Play", action: submit).buttonStyle(KitPrimaryButtonStyle())
                        .disabled(coachTurn || WordRelayGame.key(typed).isEmpty).accessibilityIdentifier("relay.play")
                }
                .disabled(coachTurn)
                if let message { Text(message).foregroundStyle(Kit.error) }
                chain(game)
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func chain(_ game: WordRelayGame) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.s) {
            SectionHeader(title: "Chain: \(game.score)")
            ForEach(Array(game.chain.enumerated().reversed()), id: \.offset) { _, link in
                HStack(alignment: .firstTextBaseline, spacing: Kit.Space.m) {
                    Text(link.word).font(Kit.Fonts.rowTitle).frame(maxWidth: .infinity, alignment: .leading)
                    Text(link.player == .coach ? "Coach" : "You").font(.subheadline.weight(.semibold))
                        .foregroundStyle(link.player == .coach ? Kit.secondary : Kit.accent)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(link.word), \(link.player == .coach ? "Coach" : "you")")
            }
        }
        .accessibilityIdentifier("relay.chain")
    }

    // MARK: Moves

    private func submit() {
        guard var current = game, current.turn == .learner else { return }
        let date = Date()
        guard current.play(typed, at: date, checker: checker) != nil else { return }
        typed = ""; now = date
        if current.isFinished { finish(current) }
        game = current
    }

    /// Ticks the turn clock, ends a turn that ran out and lets the Coach play after a short pause.
    private func runClock() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(200))
            guard var current = game, !current.isFinished else { continue }
            let date = Date()
            now = date
            if current.turn == .coach {
                try? await Task.sleep(for: Self.coachPause)
                guard !Task.isCancelled, var latest = game, latest.turn == .coach, !latest.isFinished else { continue }
                let played = Date()
                latest.coachPlays(at: played)
                now = played
                if latest.isFinished { finish(latest) } else { typing = true }
                game = latest
            } else if current.expire(at: date) {
                finish(current)
                game = current
            }
        }
    }

    private func finish(_ finished: WordRelayGame) {
        typing = false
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
        let words = WordRelayGame.coachWords(picker: picker, pack: pack, using: &generator)
        let start = Date()
        game = WordRelayGame(coachWords: words, bank: bank, startedAt: start)
        gameID = UUID(); typed = ""; now = start; message = nil; loaded = true
        typing = game != nil
    }
}
