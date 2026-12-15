import SwiftUI

/// Crossword (spec #13): a small grid built from the learner's words, meanings as clues. Choose a clue (or tap a square),
/// type or dictate the word, and it is checked at once. Show word fills a word the learner can't find (it counts as
/// missed). Solving every word finishes the game and saves a game record; leaving early saves nothing (ADR-0014).
struct CrosswordGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var game: CrosswordGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var selected: String?
    @State private var typed = ""
    @State private var outcome: CrosswordGame.Outcome?
    @State private var showResults = false
    @State private var message: String?
    @FocusState private var typing: Bool

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .crossword, title: "\(game.score) of \(game.entries.count) right",
                                    detail: game.isPerfect ? "Perfect game." : nil, rows: game.results,
                                    storage: storage, bank: bank, onAgain: newGame)
            } else if let game {
                play(game)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Crossword", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Crossword").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
    }

    // MARK: Play

    private var sideBySide: Bool { sizeClass == .regular && !textSize.isAccessibilitySize }

    private func play(_ game: CrosswordGame) -> some View {
        ScrollView {
            let layout = sideBySide
                ? AnyLayout(HStackLayout(alignment: .top, spacing: Kit.Space.xl))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: Kit.Space.xl))
            layout {
                VStack(alignment: .leading, spacing: Kit.Space.xl) {
                    HStack(spacing: Kit.Space.m) {
                        KitProgressBar(value: Double(game.doneCount) / Double(game.entries.count), height: 10)
                        Text("\(game.doneCount) of \(game.entries.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(Kit.secondary).accessibilityIdentifier("crossword.progress")
                    }
                    grid(game)
                    answerArea(game)
                    if let message { Text(message).foregroundStyle(Kit.error) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                clues(game).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20).frame(maxWidth: sideBySide ? 1_000 : 700).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func grid(_ game: CrosswordGame) -> some View {
        let highlighted = Set(game.entries.first { $0.id == selected }?.cells ?? [])
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: game.width)
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(0..<(game.width * game.height), id: \.self) { index in
                let cell = CrosswordGame.Cell(row: index / game.width, column: index % game.width)
                square(game, cell, highlighted: highlighted.contains(cell))
            }
        }
        .frame(maxWidth: CGFloat(game.width) * 48)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Crossword grid")
        .accessibilityValue("\(game.doneCount) of \(game.entries.count) words done")
        .accessibilityIdentifier("crossword.grid")
    }

    @ViewBuilder private func square(_ game: CrosswordGame, _ cell: CrosswordGame.Cell, highlighted: Bool) -> some View {
        if game.letter(at: cell) == nil {
            Color.clear.aspectRatio(1, contentMode: .fit)
        } else {
            let shown = game.shown(at: cell)
            let byShowWord = game.entries(at: cell).allSatisfy { !game.isSolved($0.id) }
            RoundedRectangle(cornerRadius: 4)
                .fill(highlighted ? Kit.accent.opacity(0.28) : Kit.surface)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(highlighted ? Kit.accent : Kit.border, lineWidth: highlighted ? 2 : 1))
                .overlay {
                    Text(shown.map(String.init) ?? " ").font(.title3.bold()).minimumScaleFactor(0.3).lineLimit(1)
                        .foregroundStyle(byShowWord ? Kit.secondary : Kit.ink).padding(2)
                }
                .overlay(alignment: .topLeading) {
                    if let number = game.number(at: cell) {
                        Text("\(number)").font(.caption2).minimumScaleFactor(0.3).lineLimit(1).foregroundStyle(Kit.secondary)
                            .frame(maxHeight: 12).padding(.leading, 2)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .contentShape(Rectangle())
                .onTapGesture { select(cell, in: game) }
        }
    }

    @ViewBuilder private func answerArea(_ game: CrosswordGame) -> some View {
        if game.isFinished {
            VStack(alignment: .leading, spacing: Kit.Space.m) {
                Label(game.isPerfect ? "Perfect grid." : "Grid complete.", systemImage: "checkmark.circle.fill")
                    .font(.headline).foregroundStyle(Kit.success).accessibilityIdentifier("crossword.feedback")
                Button("See results") { showResults = true }.buttonStyle(KitPrimaryButtonStyle())
                    .accessibilityIdentifier("crossword.results")
            }
        } else if let entry = game.entries.first(where: { $0.id == selected }) {
            let done = game.isDone(entry.id)
            KitCard {
                Text("\(entry.number) \(entry.direction.rawValue.capitalized) · \(entry.answer.count) letters")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary)
                Text(entry.meaning).font(.title3).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("crossword.clue")
                TextField("Type the word", text: $typed)
                    .textFieldStyle(KitFieldStyle())
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.done).focused($typing)
                    .onSubmit { check(entry) }
                    .accessibilityIdentifier("crossword.field")
                    .dictation($typed)
                    .disabled(done)
                let buttons = textSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Kit.Space.m))
                    : AnyLayout(HStackLayout(spacing: Kit.Space.m))
                buttons {
                    Button("Check") { check(entry) }.buttonStyle(KitPrimaryButtonStyle())
                        .disabled(done || typed.allSatisfy { !$0.isLetter }).accessibilityIdentifier("crossword.check")
                    Button("Show word") { show(entry) }.buttonStyle(KitSecondaryButtonStyle())
                        .disabled(done).accessibilityIdentifier("crossword.show")
                }
                if let outcome {
                    Label(outcome == .right ? "Right." : "Not quite. Try again.",
                          systemImage: outcome == .right ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.headline).foregroundStyle(outcome == .right ? Kit.success : Kit.error)
                        .accessibilityIdentifier("crossword.feedback")
                }
            }
        }
    }

    private func clues(_ game: CrosswordGame) -> some View {
        VStack(alignment: .leading, spacing: Kit.Space.m) {
            ForEach(CrosswordGame.Direction.allCases, id: \.self) { direction in
                let list = game.entries.enumerated().filter { $0.element.direction == direction }
                if !list.isEmpty {
                    SectionHeader(title: direction.rawValue.capitalized)
                    ForEach(list, id: \.element.id) { index, entry in clueRow(game, entry, index: index) }
                }
            }
        }
    }

    private func clueRow(_ game: CrosswordGame, _ entry: CrosswordGame.Entry, index: Int) -> some View {
        let isSelected = entry.id == selected
        let solved = game.isSolved(entry.id), shown = game.isRevealed(entry.id)
        return Button { choose(entry.id) } label: {
            HStack(alignment: .firstTextBaseline, spacing: Kit.Space.m) {
                Text("\(entry.number)").font(.headline).monospacedDigit()
                VStack(alignment: .leading, spacing: Kit.Space.xs) {
                    Text(entry.meaning).fixedSize(horizontal: false, vertical: true)
                    if solved || shown { Text(entry.answer).font(.subheadline.weight(.semibold)).foregroundStyle(Kit.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if solved || shown {
                    Image(systemName: solved ? "checkmark.circle.fill" : "eye.fill")
                        .foregroundStyle(solved ? Kit.success : Kit.secondary)
                }
            }
            .padding(Kit.Space.m)
            .background(isSelected ? Kit.accent.opacity(0.18) : Kit.surface, in: RoundedRectangle(cornerRadius: Kit.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Kit.Radius.control).stroke(isSelected ? Kit.accent : Kit.border, lineWidth: isSelected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.number) \(entry.direction.rawValue), \(entry.answer.count) letters. \(entry.meaning)")
        .accessibilityValue(solved ? "\(entry.answer), solved" : shown ? "\(entry.answer), shown" : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("crossword.clue.\(index)")
    }

    // MARK: Moves

    private func choose(_ id: String) {
        guard id != selected else { return }
        selected = id; typed = ""; outcome = nil
    }

    /// A tapped square picks its word; tapping a crossing again switches between across and down.
    private func select(_ cell: CrosswordGame.Cell, in game: CrosswordGame) {
        let through = game.entries(at: cell)
        guard let first = through.first else { return }
        if let current = through.firstIndex(where: { $0.id == selected }), through.count > 1 {
            choose(through[(current + 1) % through.count].id)
        } else {
            choose(first.id)
        }
    }

    private func check(_ entry: CrosswordGame.Entry) {
        guard var current = game, let result = current.enter(typed, for: entry.id) else { return }
        outcome = result
        if result == .right { moveOn(from: entry, in: current) }
        game = current
        if current.isFinished { typing = false; finish(current) }
    }

    private func show(_ entry: CrosswordGame.Entry) {
        guard var current = game, current.reveal(entry.id) else { return }
        game = current
        moveOn(from: entry, in: current)
        outcome = nil
        if current.isFinished { typing = false; finish(current) }
    }

    /// After a word is done, the next clue not yet done (wrapping round), keeping the right-answer line.
    private func moveOn(from entry: CrosswordGame.Entry, in game: CrosswordGame) {
        let start = game.entries.firstIndex(of: entry) ?? 0
        let order = game.entries[(start + 1)...] + game.entries[..<start]
        guard let next = order.first(where: { !game.isDone($0.id) }) else { return }
        selected = next.id; typed = ""
    }

    private func finish(_ finished: CrosswordGame) {
        do {
            guard let repository = storage.repository else { throw LearnerStorageError.unavailable }
            try repository.finishGame(finished, id: gameID, epoch: repository.learningDataEpoch())
        } catch { message = "This game could not be saved." }
    }

    private func newGame() {
        let state = (try? storage.repository?.lexiconState()) ?? LexiconState()
        let enrollments = (try? storage.repository?.vocabularyEnrollments()) ?? []
        let rank = storage.levelGate(install: CurriculumCatalogLoader.bundled).unlockedLevels.last ?? "A1"
        var generator = SeededGenerator(seed: Self.testSeed ?? UUID().uuidString)
        let picker = WordGamePicker(bank: bank, enrollments: enrollments, rank: rank, hidden: state.hidden)
        let words = picker.words(for: .crossword, count: CrosswordGame.candidateCount, pack: pack, using: &generator)
        game = CrosswordGame(words: words, using: &generator)
        selected = game?.entries.first?.id
        gameID = UUID(); typed = ""; outcome = nil; showResults = false; message = nil; loaded = true
    }

    /// UI tests fix the grid with `SC_GAME_SEED` (the same grid every game); release builds always use a new seed.
    private static var testSeed: String? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["SC_GAME_SEED"]
        #else
        return nil
        #endif
    }
}
