import Foundation

// MARK: Word Search (spec #13, ticket #24, ADR-0014)

/// One cell of a square letter grid: row from the top, column from the left.
struct GridCell: Hashable, Codable {
    var row: Int
    var column: Int
}

/// A seeded square letter grid with words hidden across, down or diagonally, each read forwards.
/// Words that don't fit are dropped, never placed broken. Pure value: no UI.
struct WordSearchGrid: Equatable {
    /// Steps a placed word reads in: across, down, diagonally down and diagonally up (always left to right).
    static let directions: [(row: Int, column: Int)] = [(0, 1), (1, 0), (1, 1), (-1, 1)]
    static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    struct Placement: Equatable, Identifiable {
        /// The id of the word this places.
        var id: String
        /// The word in grid letters (A–Z).
        var text: String
        var cells: [GridCell]
    }

    let size: Int
    /// `letters[row][column]`, each A–Z.
    private(set) var letters: [[Character]]
    /// Placed words in the order given. Words that didn't fit are not here.
    private(set) var placements: [Placement] = []

    /// The grid form of a word: upper-case A–Z, or nil when it has any other character.
    static func gridText(_ word: String) -> String? {
        let text = word.uppercased()
        guard !text.isEmpty, text.allSatisfy({ alphabet.contains($0) }) else { return nil }
        return text
    }

    /// Places up to `limit` words, crossing only on equal letters, then fills the rest with random letters. The first `limit`
    /// words go in longest first (the hardest fit while the grid is empty); later words are spares, tried in order when an
    /// earlier one didn't fit. `words` are (id, text); texts that aren't A–Z are dropped.
    init<G: RandomNumberGenerator>(size: Int, words: [(id: String, text: String)], limit: Int = .max, using generator: inout G) {
        self.size = size
        var board: [[Character?]] = Array(repeating: Array(repeating: nil, count: size), count: size)
        var placed: [Placement] = []
        let byLength = words.enumerated().sorted {
            ($0.offset < limit ? 0 : 1, -$0.element.text.count, $0.offset) < ($1.offset < limit ? 0 : 1, -$1.element.text.count, $1.offset)
        }
        for (_, word) in byLength where placed.count < limit {
            guard let text = Self.gridText(word.text), text.count <= size,
                  !placed.contains(where: { $0.id == word.id || $0.text == text }) else { continue }
            let letters = Array(text)
            var options: [[GridCell]] = []
            for direction in Self.directions {
                for row in 0..<size {
                    for column in 0..<size {
                        let cells = (0..<letters.count).map { GridCell(row: row + direction.row * $0, column: column + direction.column * $0) }
                        guard cells.allSatisfy({ Self.contains($0, size: size) }) else { continue }
                        if zip(cells, letters).allSatisfy({ board[$0.row][$0.column] == nil || board[$0.row][$0.column] == $1 }) {
                            options.append(cells)
                        }
                    }
                }
            }
            guard let cells = options.randomElement(using: &generator) else { continue }
            for (cell, letter) in zip(cells, letters) { board[cell.row][cell.column] = letter }
            placed.append(Placement(id: word.id, text: text, cells: cells))
        }
        let order = words.map(\.id)
        placements = placed.sorted { (order.firstIndex(of: $0.id) ?? 0) < (order.firstIndex(of: $1.id) ?? 0) }
        letters = board.map { row in row.map { $0 ?? Self.alphabet.randomElement(using: &generator)! } }
    }

    static func contains(_ cell: GridCell, size: Int) -> Bool {
        (0..<size).contains(cell.row) && (0..<size).contains(cell.column)
    }

    func letter(at cell: GridCell) -> Character { letters[cell.row][cell.column] }

    /// The letters along `cells`, in order.
    func text(along cells: [GridCell]) -> String { String(cells.map(letter(at:))) }

    /// The cells of a straight line (across, down or diagonal, either way) from `start` to `end`, or nil when the two
    /// cells are not on one line or either is off the grid. One cell when they are the same.
    func line(from start: GridCell, to end: GridCell) -> [GridCell]? {
        guard Self.contains(start, size: size), Self.contains(end, size: size) else { return nil }
        let dRow = end.row - start.row, dColumn = end.column - start.column
        guard dRow == 0 || dColumn == 0 || abs(dRow) == abs(dColumn) else { return nil }
        let steps = max(abs(dRow), abs(dColumn))
        return (0...steps).map { GridCell(row: start.row + dRow.signum() * $0, column: start.column + dColumn.signum() * $0) }
    }
}

/// Word Search (spec #13): a letter grid (8×8 on iPhone, 10×10 on iPad) with 6–8 hidden words and their meanings as clues.
/// A straight selection that spells a word forwards finds it. Finding every word finishes the game; a selection in a
/// direction words are placed in that spells no word is a miss, and a game with no miss is perfect. Never grades review cards (ADR-0014).
struct WordSearchGame: WordGameRules, Equatable {
    static let game = WordGame.wordSearch
    static let phoneSize = 8
    static let padSize = 10
    /// A game starts only when at least `minWords` fit; it places at most `maxWords`.
    static let minWords = 6
    static let maxWords = 8
    /// Words to ask the picker for: `maxWords` plus spares for words that don't fit.
    static let candidateCount = 16
    static let wordLengths = 3...phoneSize

    enum Outcome: Equatable {
        case found(String)
        case miss
    }

    struct Clue: Equatable, Identifiable {
        var wordID: String
        var lemma: String
        var meaning: String
        var id: String { wordID }
    }

    let grid: WordSearchGrid
    /// One clue per placed word, in the order the picker gave.
    let clues: [Clue]
    /// Ids of found words, in the order found.
    private(set) var found: [String] = []
    /// The cells each found word was selected on (usually its placement; a random fill can spell a word twice).
    private(set) var foundSelections: [String: [GridCell]] = [:]
    private(set) var misses = 0

    /// Builds a game from the picker's words. Nil when fewer than `minWords` of them fit the grid.
    init?<G: RandomNumberGenerator>(words: [LexiconWord], size: Int, using generator: inout G) {
        let usable = words.filter { WordGame.wordSearch.canUse($0) }
        let grid = Self.bestGrid(size: size, words: usable.map { ($0.id, $0.lemma) }, using: &generator)
        guard grid.placements.count >= Self.minWords else { return nil }
        let byID = Dictionary(usable.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.grid = grid
        clues = grid.placements.compactMap { placement in
            byID[placement.id].map { Clue(wordID: $0.id, lemma: $0.lemma, meaning: $0.meaning) }
        }
    }

    /// Layouts to try: long words can box a small grid in, so the builder keeps the first layout that places `maxWords`,
    /// or else the one that placed most.
    static let layoutAttempts = 12

    static func bestGrid<G: RandomNumberGenerator>(size: Int, words: [(id: String, text: String)], using generator: inout G) -> WordSearchGrid {
        var best = WordSearchGrid(size: size, words: words, limit: maxWords, using: &generator)
        for _ in 1..<layoutAttempts where best.placements.count < maxWords {
            let next = WordSearchGrid(size: size, words: words, limit: maxWords, using: &generator)
            if next.placements.count > best.placements.count { best = next }
        }
        return best
    }

    var isFinished: Bool { found.count == clues.count }
    var score: Int { found.count }
    var isPerfect: Bool { isFinished && misses == 0 }

    var results: [WordGameResultRow] {
        found.compactMap { id in clues.first { $0.wordID == id } }
            .map { WordGameResultRow(wordID: $0.wordID, lemma: $0.lemma, meaning: $0.meaning, correct: true) }
    }

    func isFound(_ wordID: String) -> Bool { found.contains(wordID) }

    /// Cells of found words, for marking them on the grid.
    var foundCells: Set<GridCell> {
        Set(foundSelections.values.flatMap { $0 })
    }

    /// Checks a selection of grid cells. It must be a straight line of at least two cells, read from its first cell.
    /// Spelling an unfound word forwards finds it; anything else straight is a miss. No move (nil) when the game is over,
    /// the selection is shorter than two cells or not straight, it reads in a direction no word is placed in (up, left,
    /// up-left or down-left: often a swipe meant to scroll, owner decision 2026-12-15, #33), or it spells a word already found.
    @discardableResult
    mutating func select(_ cells: [GridCell]) -> Outcome? {
        guard !isFinished, cells.count >= 2, let first = cells.first, let last = cells.last,
              grid.line(from: first, to: last) == cells else { return nil }
        let step = (row: (last.row - first.row).signum(), column: (last.column - first.column).signum())
        guard WordSearchGrid.directions.contains(where: { $0 == step }) else { return nil }
        let text = grid.text(along: cells)
        if let placement = grid.placements.first(where: { $0.text == text && !found.contains($0.id) }) {
            found.append(placement.id)
            foundSelections[placement.id] = cells
            return .found(placement.id)
        }
        if grid.placements.contains(where: { $0.text == text }) { return nil }
        misses += 1
        return .miss
    }
}
