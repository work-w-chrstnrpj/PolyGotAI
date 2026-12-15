import SwiftUI

/// Hangman (spec #13, #17): the meaning is shown and the learner guesses the word with on-screen letter buttons (no typing
/// field). Each miss lets one step of air out of the balloon. Finishing shows the shared results screen and saves a game
/// record through the game log; leaving early saves nothing (ADR-0014).
struct HangmanGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @State private var game: HangmanGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var showResults = false
    @State private var message: String?

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .hangman, title: game.isWon ? "You found it" : "Out of air",
                                    detail: game.isPerfect ? "Perfect game." : nil, rows: game.results,
                                    storage: storage, bank: bank, onAgain: newGame)
            } else if let game {
                play(game)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Hangman", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Hangman").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
    }

    // MARK: Play

    private func play(_ game: HangmanGame) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.xl) {
                HStack(alignment: .center, spacing: Kit.Space.l) {
                    HangmanBalloon(air: game.airLeft)
                    Text("\(game.airLeft) of \(HangmanGame.missLimit)").font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Kit.secondary).accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity)
                KitCard {
                    Text("Meaning").font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    Text(game.meaning).font(.title3).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hangman.meaning")
                }
                word(game)
                keyboard(game)
                if game.isFinished { end(game) }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }

    private func word(_ game: HangmanGame) -> some View {
        let slots = game.slots
        let shown = game.isFinished ? game.answer.map { Optional($0) } : slots
        return Text(shown.map { $0.map { String($0).uppercased() } ?? "_" }.joined(separator: " "))
            .font(.system(.title, design: .monospaced).weight(.bold))
            .foregroundStyle(game.isLost ? Kit.error : Kit.ink)
            .minimumScaleFactor(0.5).lineLimit(2)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(shown.map { $0.map { String($0) } ?? "blank" }.joined(separator: ", "))
            .accessibilityValue("\(slots.count) letters")
            .accessibilityIdentifier("hangman.word")
    }

    private func keyboard(_ game: HangmanGame) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: Kit.Space.s)], spacing: Kit.Space.s) {
            ForEach(HangmanGame.letters, id: \.self) { letter in
                let status = game.status(of: letter)
                Button { guess(letter) } label: {
                    Text(String(letter).uppercased()).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(KitChipStyle(selected: status == .hit))
                .overlay(Capsule().stroke(status == .miss ? Kit.error : .clear))
                .opacity(status == .miss ? 0.5 : 1)
                .disabled(status != nil || game.isFinished)
                .accessibilityLabel(String(letter).uppercased())
                .accessibilityValue(status == .hit ? "In the word" : status == .miss ? "Not in the word" : "")
                .accessibilityIdentifier("hangman.letter.\(letter)")
            }
        }
    }

    private func end(_ game: HangmanGame) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.m) {
            Label(game.isWon ? "Right." : "The word is “\(game.lemma)”.",
                  systemImage: game.isWon ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.headline).foregroundStyle(game.isWon ? Kit.success : Kit.error)
                .accessibilityIdentifier("hangman.feedback")
            Button("See results") { showResults = true }.buttonStyle(KitPrimaryButtonStyle())
                .accessibilityIdentifier("hangman.results")
        }
    }

    // MARK: Moves

    private func guess(_ letter: Character) {
        guard var current = game, current.guess(letter) != nil else { return }
        if current.isFinished { finish(current) }
        game = current
    }

    private func finish(_ finished: HangmanGame) {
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
        game = HangmanGame(words: picker.words(for: .hangman, count: 1, pack: pack, using: &generator))
        gameID = UUID(); showResults = false; message = nil; loaded = true
    }
}

/// The balloon: six steps of air, one lost per miss. Smaller and lower as air leaves; described for VoiceOver.
struct HangmanBalloon: View {
    var air: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func description(air: Int) -> String {
        air == 0 ? "Balloon, out of air" : "Balloon, \(air) of \(HangmanGame.missLimit) steps of air left"
    }

    var body: some View {
        let fill = Double(air) / Double(HangmanGame.missLimit)
        Image(systemName: air == 0 ? "balloon" : "balloon.fill")
            .resizable().scaledToFit()
            .foregroundStyle(air == 0 ? Kit.secondary : Kit.accent)
            .frame(width: 40 + 50 * fill, height: 56 + 70 * fill)
            .frame(width: 90, height: 126, alignment: .bottom)
            .animation(reduceMotion ? nil : .spring(duration: 0.35), value: air)
            .accessibilityElement()
            .accessibilityLabel(Self.description(air: air))
            .accessibilityIdentifier("hangman.balloon")
    }
}
