import SwiftUI

/// Gaps (spec #13): an example sentence with the word blanked. Type it (with the dictation button), dictate it, or show
/// the choices and pick one. Right or wrong shows at once. After ten words the results screen lists every word.
/// Finishing saves a game record through the game log; leaving early saves nothing (ADR-0014).
struct GapsGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @State private var game: GapsGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var typed = ""
    @State private var showChoices = false
    @State private var showResults = false
    @State private var picked: String?
    @State private var message: String?
    @Environment(\.dynamicTypeSize) private var textSize
    @FocusState private var typing: Bool

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .gaps, title: "\(game.score) of \(game.items.count) right",
                                    detail: game.isPerfect ? "Perfect game." : nil, rows: game.results,
                                    storage: storage, bank: bank, onAgain: newGame)
            } else if let game, let item = game.current {
                play(game, item)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Gaps", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Gaps").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
    }

    // MARK: Play

    private func play(_ game: GapsGame, _ item: GapsGame.Item) -> some View {
        let outcome = game.lastOutcome
        return ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.xl) {
                HStack(spacing: Kit.Space.m) {
                    KitProgressBar(value: Double(game.position) / Double(game.items.count), height: 10)
                    Text("\(game.position + 1) of \(game.items.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Kit.secondary).accessibilityIdentifier("gaps.position")
                }
                KitCard {
                    Text("Fill the gap").font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                    Text(sentence(item, outcome: outcome)).font(.title3)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(item.sentence.replacingOccurrences(of: "___", with: outcome == nil ? "blank" : item.answer))
                        .accessibilityIdentifier("gaps.sentence")
                }
                answerArea(item, locked: outcome != nil)
                if let outcome { feedback(outcome, item, isLast: game.position == game.items.count - 1) }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func sentence(_ item: GapsGame.Item, outcome: GapsGame.Outcome?) -> AttributedString {
        let parts = item.sentence.components(separatedBy: "___")
        var text = AttributedString(parts.first ?? "")
        var gap = AttributedString(outcome == nil ? "_____" : item.answer)
        gap.foregroundColor = outcome == nil ? Kit.accent : (outcome == .right ? Kit.success : Kit.error)
        gap.font = .title3.bold()
        text.append(gap)
        text.append(AttributedString(parts.dropFirst().joined(separator: "___")))
        return text
    }

    @ViewBuilder private func answerArea(_ item: GapsGame.Item, locked: Bool) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.m) {
            TextField("Type the word", text: $typed)
                .textFieldStyle(KitFieldStyle())
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .submitLabel(.done).focused($typing)
                .onSubmit { submit(typed) }
                .accessibilityIdentifier("gaps.field")
                .dictation($typed)
            let buttons = textSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Kit.Space.m))
                : AnyLayout(HStackLayout(spacing: Kit.Space.m))
            buttons {
                Button("Check") { submit(typed) }.buttonStyle(KitPrimaryButtonStyle())
                    .disabled(AnswerChecker.words(in: typed).isEmpty).accessibilityIdentifier("gaps.check")
                if !showChoices {
                    Button("Show choices") { showChoices = true; typing = false }.buttonStyle(KitSecondaryButtonStyle())
                        .accessibilityIdentifier("gaps.showChoices")
                }
            }
            if showChoices {
                ForEach(Array(item.choices.enumerated()), id: \.offset) { index, choice in
                    let mark = !locked ? nil : choice == item.answer ? "Right answer" : choice == picked ? "Your answer" : nil
                    Button(choice) { submit(choice) }
                        .buttonStyle(KitChipStyle(selected: mark != nil))
                        .overlay(Capsule().stroke(mark == "Your answer" ? Kit.error : .clear))
                        .accessibilityValue(mark ?? "")
                        .accessibilityIdentifier("gaps.choice.\(index)")
                }
            }
        }
        .disabled(locked)
    }

    private func feedback(_ outcome: GapsGame.Outcome, _ item: GapsGame.Item, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.m) {
            Label(outcome == .right ? "Right." : "The word is “\(item.answer)”.",
                  systemImage: outcome == .right ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.headline).foregroundStyle(outcome == .right ? Kit.success : Kit.error)
                .accessibilityIdentifier("gaps.feedback")
            Button(isLast ? "See results" : "Next", action: next).buttonStyle(KitPrimaryButtonStyle())
                .accessibilityIdentifier("gaps.next")
        }
    }

    // MARK: Moves

    private func submit(_ text: String) {
        guard var current = game, current.answer(text) != nil else { return }
        typing = false; picked = text
        if current.isFinished { finish(current) }
        game = current
    }

    private func next() {
        guard var current = game else { return }
        current.advance()
        typed = ""; showChoices = false; picked = nil
        if current.current == nil { showResults = true }
        game = current
    }

    private func finish(_ finished: GapsGame) {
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
        let words = picker.words(for: .gaps, count: GapsGame.wordCount, pack: pack, using: &generator)
        game = GapsGame(words: words, bank: bank, using: &generator)
        gameID = UUID(); typed = ""; showChoices = false; showResults = false; message = nil; loaded = true
    }
}
