import Foundation

/// Crossword (spec #13): a small seeded crossword of 5–8 words with their meanings as clues. Every word crosses another;
/// words that don't fit are dropped, so the grid is never broken. The learner enters a word for a clue and it is checked at
/// once. Solving (or showing) every word finishes the game; no wrong entry and no shown word is a perfect game.
/// Never grades review cards (ADR-0014).
struct CrosswordGame: WordGameRules, Equatable {
    static let game = WordGame.crossword
    static let minWords = 5
    static let maxWords = 8
    /// Longest side of the grid, so it fits an iPhone screen.
    static let maxSize = 11
    static let minLength = 3
    static let maxLength = 10
    /// How many words the picker offers the builder; most are dropped.
    static let candidateCount = 24

    enum Direction: String, CaseIterable, Equatable { case across, down }
    enum Outcome: Equatable { case right, wrong }

    struct Cell: Hashable, Comparable {
        var row: Int
        var column: Int
        static func < (lhs: Cell, rhs: Cell) -> Bool { (lhs.row, lhs.column) < (rhs.row, rhs.column) }
        func moved(_ direction: Direction, by steps: Int) -> Cell {
            direction == .across ? Cell(row: row, column: column + steps) : Cell(row: row + steps, column: column)
        }
    }

    struct Entry: Equatable, Identifiable {
        var wordID: String
        var lemma: String
        /// The clue.
        var meaning: String
        /// The lemma in capitals: the letters in the grid.
        var answer: String
        var row: Int
        var column: Int
        var direction: Direction
        /// The clue number shown in its first cell.
        var number: Int
        var id: String { wordID }
        var cells: [Cell] { (0..<answer.count).map { Cell(row: row, column: column).moved(direction, by: $0) } }
    }

    /// Across clues, then down clues, each in number order.
    private(set) var entries: [Entry]
    let width: Int
    let height: Int
    private let letters: [Cell: Character]
    private(set) var solved: Set<String> = []
    /// Words shown with Show word.
    private(set) var revealed: Set<String> = []
    /// Words that had at least one wrong entry.
    private(set) var wrong: Set<String> = []

    /// Whether a word can go in a crossword: one word of plain letters, 3–10 long, whose meaning doesn't contain it.
    static func canUse(_ word: LexiconWord) -> Bool {
        let lemma = word.lemma.lowercased()
        return (minLength...maxLength).contains(lemma.count) && lemma.allSatisfy { ("a"..."z").contains($0) }
            && !word.meaning.lowercased().contains(lemma)
    }

    /// Builds a crossword from the picker's words, keeping their order as priority. Nil when fewer than five fit.
    init?<G: RandomNumberGenerator>(words: [LexiconWord], using generator: inout G) {
        var seen = Set<String>()
        let pool = words.filter { Self.canUse($0) && seen.insert($0.lemma.uppercased()).inserted }
        // The first word anchors the grid. If it leaves too few crossings, try the next words as the anchor.
        var built: [Builder.Placement]?
        for anchor in pool.indices.prefix(6) {
            var builder = Builder()
            let placed = builder.build(pool: [pool[anchor]] + pool.enumerated().filter { $0.offset != anchor }.map(\.element), using: &generator)
            if placed.count >= Self.minWords { built = placed; break }
        }
        guard let built else { return nil }

        let minRow = built.flatMap(\.cells).map(\.row).min() ?? 0
        let minColumn = built.flatMap(\.cells).map(\.column).min() ?? 0
        let shifted = built.map { placement in
            var moved = placement
            moved.start = Cell(row: placement.start.row - minRow, column: placement.start.column - minColumn)
            return moved
        }
        var letters: [Cell: Character] = [:]
        for placement in shifted { for (cell, letter) in zip(placement.cells, placement.answer) { letters[cell] = letter } }
        self.letters = letters
        width = (letters.keys.map(\.column).max() ?? 0) + 1
        height = (letters.keys.map(\.row).max() ?? 0) + 1

        let starts = Set(shifted.map(\.start)).sorted()
        let numbers = Dictionary(uniqueKeysWithValues: starts.enumerated().map { ($1, $0 + 1) })
        let unordered: [Entry] = shifted.map { placement in
            Entry(wordID: placement.word.id, lemma: placement.word.lemma, meaning: placement.word.meaning,
                  answer: String(placement.answer), row: placement.start.row, column: placement.start.column,
                  direction: placement.direction, number: numbers[placement.start] ?? 0)
        }
        var ordered: [Entry] = []
        for direction in Direction.allCases {
            ordered += unordered.filter { $0.direction == direction }.sorted { $0.number < $1.number }
        }
        entries = ordered
    }

    // MARK: Reading the grid

    /// Every cell that holds a letter, in reading order.
    var cells: [Cell] { letters.keys.sorted() }
    /// The answer letter in a cell; nil for a blank square.
    func letter(at cell: Cell) -> Character? { letters[cell] }
    /// The letter the learner sees: filled once a word through the cell is solved or shown.
    func shown(at cell: Cell) -> Character? {
        entries(at: cell).contains { isDone($0.id) } ? letters[cell] : nil
    }
    /// The words through a cell (one, or two at a crossing), across first.
    func entries(at cell: Cell) -> [Entry] { entries.filter { $0.cells.contains(cell) } }
    /// The clue number printed in a cell, if a word starts there.
    func number(at cell: Cell) -> Int? { entries.first { Cell(row: $0.row, column: $0.column) == cell }?.number }
    func isSolved(_ id: String) -> Bool { solved.contains(id) }
    func isRevealed(_ id: String) -> Bool { revealed.contains(id) }
    func isDone(_ id: String) -> Bool { solved.contains(id) || revealed.contains(id) }
    var doneCount: Int { entries.filter { isDone($0.id) }.count }

    // MARK: WordGameRules

    var isFinished: Bool { entries.allSatisfy { isDone($0.id) } }
    /// Words solved without a wrong entry.
    var score: Int { entries.filter { solved.contains($0.id) && !wrong.contains($0.id) }.count }
    var isPerfect: Bool { isFinished && wrong.isEmpty && revealed.isEmpty }
    var results: [WordGameResultRow] {
        entries.map { WordGameResultRow(wordID: $0.wordID, lemma: $0.lemma, meaning: $0.meaning,
                                        correct: solved.contains($0.id) && !wrong.contains($0.id)) }
    }

    // MARK: Moves

    /// Checks a typed or dictated word for a clue. Case, spaces and punctuation are ignored. Nil (no move) when the entry is
    /// blank, the clue is unknown or already done.
    @discardableResult
    mutating func enter(_ text: String, for id: String) -> Outcome? {
        let typed = String(text.uppercased().filter { ("A"..."Z").contains($0) })
        guard !typed.isEmpty, let entry = entries.first(where: { $0.id == id }), !isDone(id) else { return nil }
        if typed == entry.answer { solved.insert(id); return .right }
        wrong.insert(id)
        return .wrong
    }

    /// Shows a word the learner can't find. It counts as missed. Returns false (no move) when it is already done.
    @discardableResult
    mutating func reveal(_ id: String) -> Bool {
        guard entries.contains(where: { $0.id == id }), !isDone(id) else { return false }
        revealed.insert(id)
        return true
    }
}

// MARK: Builder

private extension CrosswordGame {
    /// Greedy placement: each word goes where it crosses the most letters already placed, with every crossword rule kept
    /// (no word touches another side by side, nothing runs on past a word's ends, the grid stays within `maxSize`).
    struct Builder {
        struct Placement {
            var word: LexiconWord
            var answer: [Character]
            var start: Cell
            var direction: Direction
            var cells: [Cell] { (0..<answer.count).map { start.moved(direction, by: $0) } }
        }

        var placements: [Placement] = []
        var letters: [Cell: Character] = [:]
        var directions: [Cell: Set<Direction>] = [:]

        mutating func build<G: RandomNumberGenerator>(pool: [LexiconWord], using generator: inout G) -> [Placement] {
            guard let first = pool.first else { return [] }
            let anchor: Direction = Bool.random(using: &generator) ? .across : .down
            place(Placement(word: first, answer: Array(first.lemma.uppercased()), start: Cell(row: 0, column: 0), direction: anchor))
            var waiting = Array(pool.dropFirst())
            var progress = true
            // Words that fit nowhere yet are tried again after others are placed; the rest are dropped.
            while progress, placements.count < CrosswordGame.maxWords {
                progress = false
                var index = 0
                while index < waiting.count, placements.count < CrosswordGame.maxWords {
                    if let best = bestPlacement(for: waiting[index], using: &generator) {
                        place(best)
                        waiting.remove(at: index)
                        progress = true
                    } else {
                        index += 1
                    }
                }
            }
            return placements
        }

        private mutating func place(_ placement: Placement) {
            placements.append(placement)
            for (cell, letter) in zip(placement.cells, placement.answer) {
                letters[cell] = letter
                directions[cell, default: []].insert(placement.direction)
            }
        }

        private func bestPlacement<G: RandomNumberGenerator>(for word: LexiconWord, using generator: inout G) -> Placement? {
            let answer = Array(word.lemma.uppercased())
            var options: [(placement: Placement, crossings: Int, area: Int)] = []
            for (cell, letter) in letters {
                for (offset, candidate) in answer.enumerated() where candidate == letter {
                    for direction in Direction.allCases where !(directions[cell]?.contains(direction) ?? false) {
                        let placement = Placement(word: word, answer: answer, start: cell.moved(direction, by: -offset), direction: direction)
                        if let fit = fit(placement) { options.append((placement, fit.crossings, fit.area)) }
                    }
                }
            }
            // Stable order before the seeded pick, so the same seed always builds the same grid.
            options.sort { ($0.placement.start, $0.placement.direction.rawValue) < ($1.placement.start, $1.placement.direction.rawValue) }
            guard let most = options.map(\.crossings).max() else { return nil }
            let best = options.filter { $0.crossings == most }
            let smallest = best.map(\.area).min() ?? 0
            return best.filter { $0.area == smallest }.randomElement(using: &generator)?.placement
        }

        /// The crossings and grid area if the placement keeps every rule; nil otherwise.
        private func fit(_ placement: Placement) -> (crossings: Int, area: Int)? {
            let across = placement.direction == .across
            let side: Direction = across ? .down : .across
            if letters[placement.start.moved(placement.direction, by: -1)] != nil { return nil }
            if letters[placement.start.moved(placement.direction, by: placement.answer.count)] != nil { return nil }
            var crossings = 0
            for (cell, letter) in zip(placement.cells, placement.answer) {
                if let existing = letters[cell] {
                    guard existing == letter, !(directions[cell]?.contains(placement.direction) ?? false) else { return nil }
                    crossings += 1
                } else if letters[cell.moved(side, by: -1)] != nil || letters[cell.moved(side, by: 1)] != nil {
                    return nil
                }
            }
            guard crossings > 0 else { return nil }
            let all = Array(letters.keys) + placement.cells
            let rows = (all.map(\.row).max() ?? 0) - (all.map(\.row).min() ?? 0) + 1
            let columns = (all.map(\.column).max() ?? 0) - (all.map(\.column).min() ?? 0) + 1
            guard rows <= CrosswordGame.maxSize, columns <= CrosswordGame.maxSize else { return nil }
            return (crossings, rows * columns)
        }
    }
}
