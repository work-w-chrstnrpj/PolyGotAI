import SwiftUI
import UIKit

/// Word Search (spec #13, ticket #24): a letter grid (8×8 on iPhone, 10×10 on iPad) with 6–8 hidden words and their meanings
/// as clues. A straight drag (finger or Apple Pencil) across, down or diagonally selects letters. Tapping a first and a last
/// letter does the same, which is how VoiceOver and Switch Control select. Finding every word saves a game record and shows
/// the results; leaving early saves nothing (ADR-0014).
struct WordSearchGameView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?
    @Environment(\.dismiss) private var dismiss
    @State private var game: WordSearchGame?
    @State private var gameID = UUID()
    @State private var loaded = false
    @State private var showResults = false
    /// The letters under the drag in progress.
    @State private var dragging: [GridCell] = []
    /// The first letter of a tap-tap selection.
    @State private var anchor: GridCell?
    @State private var lastOutcome: WordSearchGame.Outcome?
    @State private var message: String?

    private var size: Int { UIDevice.current.userInterfaceIdiom == .pad ? WordSearchGame.padSize : WordSearchGame.phoneSize }

    var body: some View {
        Group {
            if !loaded {
                Text("One moment.").foregroundStyle(Kit.secondary).padding(20)
            } else if let game, showResults {
                WordGameResultsView(game: .wordSearch, title: "\(game.score) of \(game.clues.count) found",
                                    detail: game.isPerfect ? "Perfect game." : nil, rows: game.results,
                                    storage: storage, bank: bank, onAgain: newGame)
                    .safeAreaInset(edge: .top) {
                        if let message { Text(message).foregroundStyle(Kit.error).padding(.horizontal, 20) }
                    }
            } else if let game {
                play(game)
            } else {
                ScrollView {
                    HeroCard(eyebrow: "Word Search", title: "Try another pack.") {
                        Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.empty.done")
                    }.padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
                }
            }
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Word Search").navigationBarTitleDisplayMode(.inline)
        .practiceScreen(area: .lexicon)
        .onAppear { if !loaded { newGame() } }
    }

    // MARK: Play

    private func play(_ game: WordSearchGame) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.l) {
                HStack(spacing: Kit.Space.m) {
                    KitProgressBar(value: Double(game.score) / Double(game.clues.count), height: 10)
                    Text("\(game.score) of \(game.clues.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Kit.secondary).accessibilityLabel("\(game.score) of \(game.clues.count) words found")
                        .accessibilityIdentifier("wordSearch.progress")
                }
                grid(game)
                feedback
                SectionHeader(title: "Clues")
                ForEach(game.clues) { clue in clueRow(clue, found: game.isFound(clue.wordID), length: length(of: clue, in: game)) }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }

    private func grid(_ game: WordSearchGame) -> some View {
        let found = game.foundCells
        let selecting = Set(dragging)
        return GeometryReader { proxy in
            let cell = proxy.size.width / CGFloat(game.grid.size)
            VStack(spacing: 0) {
                ForEach(0..<game.grid.size, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<game.grid.size, id: \.self) { column in
                            let position = GridCell(row: row, column: column)
                            letter(game.grid.letter(at: position), at: position, side: cell,
                                   found: found.contains(position), selecting: selecting.contains(position) || anchor == position)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in drag(from: value.startLocation, to: value.location, side: cell, grid: game.grid) }
                .onEnded { value in endDrag(at: value.startLocation, side: cell, grid: game.grid) })
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(Kit.Space.s)
        .kitSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Letter grid")
        .accessibilityIdentifier("wordSearch.grid")
    }

    private func letter(_ value: Character, at position: GridCell, side: CGFloat, found: Bool, selecting: Bool) -> some View {
        Text(String(value))
            .font(.system(size: side * 0.5, weight: .semibold, design: .rounded))
            .foregroundStyle(selecting ? Kit.onAccent : Kit.ink)
            .frame(width: side, height: side)
            .background {
                RoundedRectangle(cornerRadius: side * 0.3)
                    .fill(selecting ? Kit.accent : found ? Kit.success.opacity(0.3) : .clear)
                    .padding(1)
            }
            .accessibilityElement()
            .accessibilityLabel("\(String(value)), row \(position.row + 1), column \(position.column + 1)")
            .accessibilityValue(selecting ? "Selected" : found ? "Found" : "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tap(position) }
            .accessibilityIdentifier("wordSearch.cell.\(position.row).\(position.column)")
    }

    @ViewBuilder private var feedback: some View {
        switch lastOutcome {
        case .found(let id):
            if let lemma = game?.clues.first(where: { $0.wordID == id })?.lemma {
                Label("Found “\(lemma)”.", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(Kit.success)
                    .accessibilityIdentifier("wordSearch.feedback")
            }
        case .miss:
            Label("No word there.", systemImage: "xmark.circle.fill").font(.headline).foregroundStyle(Kit.error)
                .accessibilityIdentifier("wordSearch.feedback")
        case nil:
            EmptyView()
        }
    }

    private func clueRow(_ clue: WordSearchGame.Clue, found: Bool, length: Int) -> some View {
        KitCard {
            HStack(alignment: .firstTextBaseline, spacing: Kit.Space.m) {
                Image(systemName: found ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(found ? Kit.success : Kit.secondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Kit.Space.xs) {
                    Text(found ? clue.lemma : "\(length) letters").font(Kit.Fonts.rowTitle)
                    Text(clue.meaning).font(Kit.Fonts.detail).foregroundStyle(Kit.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(found ? "\(clue.lemma), found. \(clue.meaning)" : "\(length) letters. \(clue.meaning)")
        .accessibilityIdentifier("wordSearch.clue.\(clue.wordID)\(fixtureEnds(of: clue))")
        .accessibilityValue(found ? "Found" : "")
    }

    /// UI tests only (`SC_WORD_SEARCH_FIXTURE=1` with a fixture store): "@row.column-row.column" of the word's first and last letter.
    private func fixtureEnds(of clue: WordSearchGame.Clue) -> String {
        guard SpeakingEnvironment.fixtureID != nil, ProcessInfo.processInfo.environment["SC_WORD_SEARCH_FIXTURE"] == "1",
              let cells = game?.grid.placements.first(where: { $0.id == clue.wordID })?.cells,
              let first = cells.first, let last = cells.last else { return "" }
        return "@\(first.row).\(first.column)-\(last.row).\(last.column)"
    }

    private func length(of clue: WordSearchGame.Clue, in game: WordSearchGame) -> Int {
        game.grid.placements.first { $0.id == clue.wordID }?.text.count ?? 0
    }

    // MARK: Moves

    private func cell(at point: CGPoint, side: CGFloat, size: Int) -> GridCell? {
        guard side > 0, point.x >= 0, point.y >= 0 else { return nil }
        let position = GridCell(row: Int(point.y / side), column: Int(point.x / side))
        return WordSearchGrid.contains(position, size: size) ? position : nil
    }

    private func drag(from start: CGPoint, to end: CGPoint, side: CGFloat, grid: WordSearchGrid) {
        guard let first = cell(at: start, side: side, size: grid.size) else { return }
        // A drag that leaves the straight line keeps the last straight part.
        if let last = cell(at: end, side: side, size: grid.size), let line = grid.line(from: first, to: last) { dragging = line }
        else if dragging.isEmpty { dragging = [first] }
    }

    private func endDrag(at start: CGPoint, side: CGFloat, grid: WordSearchGrid) {
        let line = dragging
        dragging = []
        if line.count >= 2 {
            anchor = nil
            submit(line)
        } else if let first = cell(at: start, side: side, size: grid.size) {
            tap(first)
        }
    }

    /// A tap picks the first letter; a second tap on the same line selects from the first letter to it.
    private func tap(_ position: GridCell) {
        guard let game else { return }
        guard let start = anchor, start != position else {
            anchor = anchor == position ? nil : position
            return
        }
        if let line = game.grid.line(from: start, to: position) {
            anchor = nil
            submit(line)
        } else {
            anchor = position
        }
    }

    private func submit(_ cells: [GridCell]) {
        guard var current = game, let outcome = current.select(cells) else { return }
        lastOutcome = outcome
        UIAccessibility.post(notification: .announcement, argument: announcement(outcome, current))
        if current.isFinished { finish(current) }
        game = current
    }

    private func announcement(_ outcome: WordSearchGame.Outcome, _ game: WordSearchGame) -> String {
        switch outcome {
        case .found(let id): "Found \(game.clues.first { $0.wordID == id }?.lemma ?? "a word")."
        case .miss: "No word there."
        }
    }

    private func finish(_ finished: WordSearchGame) {
        do {
            guard let repository = storage.repository else { throw LearnerStorageError.unavailable }
            try repository.finishGame(finished, id: gameID, epoch: repository.learningDataEpoch())
        } catch { message = "This game could not be saved." }
        showResults = true
    }

    private func newGame() {
        let state = (try? storage.repository?.lexiconState()) ?? LexiconState()
        let enrollments = (try? storage.repository?.vocabularyEnrollments()) ?? []
        let rank = storage.levelGate(install: CurriculumCatalogLoader.bundled).unlockedLevels.last ?? "A1"
        var generator = SeededGenerator(seed: UUID().uuidString)
        let picker = WordGamePicker(bank: bank, enrollments: enrollments, rank: rank, hidden: state.hidden)
        let words = picker.words(for: .wordSearch, count: WordSearchGame.candidateCount, pack: pack, using: &generator)
        game = WordSearchGame(words: words, size: size, using: &generator)
        gameID = UUID(); dragging = []; anchor = nil; lastOutcome = nil; showResults = false; message = nil; loaded = true
    }
}
