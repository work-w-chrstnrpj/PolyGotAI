import SwiftUI

/// Challenge (spec #13): ten questions of four kinds, one at a time, with three lives. Tap a choice; right or wrong shows at
/// once. A wrong answer costs a life; at 0 lives the game ends. Finishing saves a game record through the game log and shows
/// the shared results; leaving early saves nothing (ADR-0014).
struct ChallengeGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @State private var game: ChallengeGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var showResults = false
    @State private var picked: String?
    @State private var message: String?

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .challenge, title: "\(game.score) of \(game.items.count) right",
                                    detail: game.isPerfect ? "Perfect game." : game.isOutOfLives ? "Out of lives." : nil,
                                    rows: game.results, storage: storage, bank: bank, onAgain: newGame)
            } else if let game, let item = game.current {
                play(game, item)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Challenge", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Challenge").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
    }

    // MARK: Play

    private func play(_ game: ChallengeGame, _ item: ChallengeGame.Item) -> some View {
        let outcome = game.lastOutcome
        return ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.xl) {
                HStack(spacing: Kit.Space.m) {
                    KitProgressBar(value: Double(game.position) / Double(game.items.count), height: 10)
                    Text("\(game.position + 1) of \(game.items.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Kit.secondary).accessibilityIdentifier("challenge.position")
                    lives(game.livesLeft)
                }
                KitCard {
                    Text(item.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    Text(item.prompt).font(.title3).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("challenge.prompt")
                }
                VStack(alignment: .leading, spacing: Kit.Space.m) {
                    ForEach(Array(item.choices.enumerated()), id: \.offset) { index, choice in
                        let mark = outcome == nil ? nil : choice == item.answer ? "Right answer" : choice == picked ? "Your answer" : nil
                        Button(choice) { submit(choice) }
                            .buttonStyle(KitChipStyle(selected: mark != nil))
                            .overlay(Capsule().stroke(mark == "Your answer" ? Kit.error : .clear))
                            .accessibilityValue(mark ?? "")
                            .accessibilityIdentifier("challenge.choice.\(index)")
                    }
                }
                .disabled(outcome != nil)
                if let outcome { feedback(outcome, item, isLast: game.isFinished) }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }

    private func lives(_ left: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<ChallengeGame.lives, id: \.self) { index in
                Image(systemName: index < left ? "heart.fill" : "heart").foregroundStyle(index < left ? Kit.error : Kit.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(left == 1 ? "1 life left" : "\(left) lives left")
        .accessibilityIdentifier("challenge.lives")
    }

    private func feedback(_ outcome: ChallengeGame.Outcome, _ item: ChallengeGame.Item, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.m) {
            Label(outcome == .right ? "Right." : "The answer is “\(item.answer)”.",
                  systemImage: outcome == .right ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.headline).foregroundStyle(outcome == .right ? Kit.success : Kit.error)
                .accessibilityIdentifier("challenge.feedback")
            Button(isLast ? "See results" : "Next", action: next).buttonStyle(KitPrimaryButtonStyle())
                .accessibilityIdentifier("challenge.next")
        }
    }

    // MARK: Moves

    private func submit(_ choice: String) {
        guard var current = game, current.answer(choice) != nil else { return }
        picked = choice
        if current.isFinished { finish(current) }
        game = current
    }

    private func next() {
        guard var current = game else { return }
        if current.isFinished { showResults = true; return }
        current.advance()
        picked = nil
        game = current
    }

    private func finish(_ finished: ChallengeGame) {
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
        let words = picker.words(for: .challenge, count: ChallengeGame.poolSize, pack: pack, using: &generator)
        game = ChallengeGame(words: words, bank: bank, using: &generator)
        gameID = UUID(); showResults = false; picked = nil; message = nil; loaded = true
    }
}
