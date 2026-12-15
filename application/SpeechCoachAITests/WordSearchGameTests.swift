import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #24 (spec #13, ADR-0014): the Word Search grid builder and rules. Pure values driven by a seeded generator.
/// Synthetic data and isolated stores only.
@Suite(.serialized)
struct WordSearchGameTests {
    private let bank = LexiconBankLoader.bundled
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    /// Fixed grid test words: short (3 letters), long (12+ letters, never fit), words that can't cross, and ones that aren't A–Z.
    private let fixedWords: [(id: String, text: String)] = [
        ("cat", "cat"), ("ox", "oxo"), ("jump", "jump"), ("quiz", "quiz"), ("whisky", "whisky"), ("rhythm", "rhythm"),
        ("garden", "garden"), ("balance", "balance"), ("elephant", "elephant"), ("triangle", "triangle"),
        ("submarine", "submarine"), ("vocabulary", "vocabulary"), ("responsibility", "responsibility"),
        ("extraordinary", "extraordinary"), ("look-after", "look after"), ("well", "well-known"), ("cafe", "café"),
    ]

    private func game(seed: UInt64, size: Int = WordSearchGame.phoneSize, rank: String = "A1") throws -> WordSearchGame {
        var generator = Seeded(state: seed)
        let words = WordGamePicker(bank: bank, enrollments: [], rank: rank)
            .words(for: .wordSearch, count: WordSearchGame.candidateCount, using: &generator)
        return try #require(WordSearchGame(words: words, size: size, using: &generator))
    }

    /// Checks one grid: size, letters, and every placed word reads forwards inside the grid in an allowed direction.
    private func checkGrid(_ grid: WordSearchGrid, size: Int, given: [(id: String, text: String)], seed: UInt64) {
        #expect(grid.size == size && grid.letters.count == size && grid.letters.allSatisfy { $0.count == size }, "seed \(seed)")
        #expect(grid.letters.joined().allSatisfy { WordSearchGrid.alphabet.contains($0) }, "seed \(seed): every cell is A–Z")
        for placement in grid.placements {
            #expect(placement.cells.allSatisfy { WordSearchGrid.contains($0, size: size) }, "seed \(seed): \(placement.text) inside")
            #expect(grid.text(along: placement.cells) == placement.text, "seed \(seed): \(placement.text) reads correctly")
            let source = given.first { $0.id == placement.id }
            #expect(source.flatMap { WordSearchGrid.gridText($0.text) } == placement.text, "seed \(seed): placed as given")
            let first = placement.cells[0], second = placement.cells[1]
            let step = (row: second.row - first.row, column: second.column - first.column)
            #expect(WordSearchGrid.directions.contains { $0 == step }, "seed \(seed): across, down or diagonal")
            #expect(grid.line(from: first, to: placement.cells.last!) == placement.cells, "seed \(seed): straight")
        }
        #expect(Set(grid.placements.map(\.id)).count == grid.placements.count, "seed \(seed): each word once")
    }

    // MARK: AC1 grid builder

    @Test("word-games/24#AC1 over 500 seeds per grid size, every placed word reads correctly and stays inside the grid")
    func ac1PropertyEveryPlacedWordReadsCorrectly() {
        for size in [WordSearchGame.phoneSize, WordSearchGame.padSize] {
            for seed in UInt64(1)...500 {
                var generator = Seeded(state: seed)
                let given = fixedWords.shuffled(using: &generator)
                let grid = WordSearchGrid(size: size, words: given, using: &generator)
                checkGrid(grid, size: size, given: given, seed: seed)
                let placedIDs = Set(grid.placements.map(\.id))
                #expect(!placedIDs.contains("responsibility") && !placedIDs.contains("extraordinary"), "seed \(seed): too long, dropped")
                #expect(!placedIDs.contains("look-after") && !placedIDs.contains("well") && !placedIDs.contains("cafe"),
                        "seed \(seed): not A–Z, dropped")
                if size == WordSearchGame.phoneSize { #expect(!placedIDs.contains("submarine") && !placedIDs.contains("vocabulary")) }
            }
        }
    }

    @Test("word-games/24#AC1 over 500 seeds per grid size, bank games place 6–8 words that read correctly, with a clue each")
    func ac1PropertyBankGames() throws {
        for size in [WordSearchGame.phoneSize, WordSearchGame.padSize] {
            for seed in UInt64(1)...500 {
                var generator = Seeded(state: seed)
                let words = WordGamePicker(bank: bank, enrollments: [], rank: seed.isMultiple(of: 2) ? "A1" : "B2")
                    .words(for: .wordSearch, count: WordSearchGame.candidateCount, using: &generator)
                guard let game = WordSearchGame(words: words, size: size, using: &generator) else {
                    Issue.record("seed \(seed), size \(size): fewer than six words fit"); continue
                }
                checkGrid(game.grid, size: size, given: words.map { ($0.id, $0.lemma) }, seed: seed)
                #expect((WordSearchGame.minWords...WordSearchGame.maxWords).contains(game.clues.count), "seed \(seed)")
                #expect(game.clues.map(\.wordID) == game.grid.placements.map(\.id), "seed \(seed): one clue per placed word")
                #expect(game.clues.allSatisfy { !$0.meaning.isEmpty && !LexiconPracticeBuilder.mentions($0.meaning, $0.lemma) })
            }
        }
    }

    @Test("word-games/24#AC1 words that don't fit are dropped, never placed broken, and the same seed builds the same grid")
    func ac1DroppedAndSeeded() {
        var full = Seeded(state: 9)
        // Twelve 8-letter words of one letter each: no two can cross, and an 8×8 grid holds far fewer.
        let crowded = (0..<12).map { (id: "w\($0)", text: String(repeating: String(WordSearchGrid.alphabet[$0]), count: 8)) }
        let grid = WordSearchGrid(size: 8, words: crowded, using: &full)
        #expect(grid.placements.count < crowded.count, "some don't fit")
        checkGrid(grid, size: 8, given: crowded, seed: 9)
        var a = Seeded(state: 42), b = Seeded(state: 42)
        #expect(WordSearchGrid(size: 10, words: fixedWords, using: &a) == WordSearchGrid(size: 10, words: fixedWords, using: &b))
        var limited = Seeded(state: 3)
        #expect(WordSearchGrid(size: 10, words: fixedWords, limit: 4, using: &limited).placements.count == 4)
        // A word that doesn't fit is replaced by a spare after the limit.
        var spare = Seeded(state: 5)
        let withSpare = [(id: "long", text: "extraordinary"), (id: "a", text: "cat"), (id: "spare", text: "dog")]
        #expect(WordSearchGrid(size: 8, words: withSpare, limit: 2, using: &spare).placements.map(\.id) == ["a", "spare"])
    }

    @Test("word-games/24#AC1 over 500 seeds, sixteen 7–8-letter words still give a full 8×8 game of eight words")
    func ac1LongWordsStillFillPhoneGrid() {
        for seed in UInt64(1)...500 {
            var generator = Seeded(state: seed)
            let words = (0..<16).map { index in
                (id: "w\(index)", text: String((0..<Int.random(in: 7...8, using: &generator)).map { _ in WordSearchGrid.alphabet.randomElement(using: &generator)! }))
            }
            let grid = WordSearchGame.bestGrid(size: WordSearchGame.phoneSize, words: words, using: &generator)
            checkGrid(grid, size: WordSearchGame.phoneSize, given: words, seed: seed)
            #expect(grid.placements.count == WordSearchGame.maxWords, "seed \(seed)")
        }
    }

    @Test("word-games/24#AC1 the game needs six words that fit; Word Search uses only A–Z words of 3–8 letters with a clue")
    func ac1CanUseAndMinimum() {
        let usable = bank.words.filter { WordGame.wordSearch.canUse($0) }
        #expect(usable.count > 100)
        #expect(usable.allSatisfy { WordSearchGrid.gridText($0.lemma).map { (3...8).contains($0.count) } == true })
        #expect(bank.words.contains { !WordGame.wordSearch.canUse($0) && $0.lemma.contains(" ") }, "phrases are left out")
        var generator = Seeded(state: 1)
        #expect(WordSearchGame(words: Array(usable.prefix(5)), size: 10, using: &generator) == nil, "fewer than six words: no game")
    }

    // MARK: AC2 selection

    @Test("word-games/24#AC2 a straight selection across, down or diagonally that spells a word forwards finds it")
    func ac2SelectionFindsWord() throws {
        let start = try game(seed: 7)
        let target = try #require(start.grid.placements.first { $0.text != String($0.text.reversed()) })
        var backwards = start
        backwards.select(Array(target.cells.reversed()))
        #expect(!backwards.isFound(target.id), "backwards is not found")
        var game = start
        #expect(game.select(target.cells) == .found(target.id))
        #expect(game.isFound(target.id))
        #expect(game.foundCells == Set(target.cells), "the word is marked on the grid")
        #expect(game.select(target.cells) == nil, "a found word again is no move")
        #expect(game.misses == 0)
    }

    @Test("word-games/24#AC2 the line between two cells is straight across, down or diagonal, or none")
    func ac2Line() throws {
        let grid = try game(seed: 2).grid
        let c = { GridCell(row: $0, column: $1) }
        #expect(grid.line(from: c(0, 0), to: c(0, 3)) == [c(0, 0), c(0, 1), c(0, 2), c(0, 3)])
        #expect(grid.line(from: c(3, 3), to: c(0, 0)) == [c(3, 3), c(2, 2), c(1, 1), c(0, 0)])
        #expect(grid.line(from: c(4, 1), to: c(1, 4)) == [c(4, 1), c(3, 2), c(2, 3), c(1, 4)])
        #expect(grid.line(from: c(0, 0), to: c(1, 2)) == nil, "a knight's move is not straight")
        #expect(grid.line(from: c(0, 0), to: c(0, 8)) == nil, "off the grid")
        #expect(grid.line(from: c(2, 2), to: c(2, 2)) == [c(2, 2)])
    }

    @Test("word-games/24#AC2 a crooked or one-letter selection is no move")
    func ac2IgnoredSelections() throws {
        var game = try game(seed: 4)
        let c = { GridCell(row: $0, column: $1) }
        #expect(game.select([c(0, 0)]) == nil)
        #expect(game.select([c(0, 0), c(1, 2)]) == nil)
        #expect(game.select([c(0, 0), c(0, 2)]) == nil, "cells must be next to each other")
        #expect(game.misses == 0)
    }

    @Test("word-games/33#AC4 (#33) a selection in a direction no word is placed in (up, left, up-left, down-left) is ignored, not a miss")
    func issue33ac4BackwardDirectionsIgnored() throws {
        let start = try game(seed: 9)
        let c = { GridCell(row: $0, column: $1) }
        let backwards: [[GridCell]] = [
            [c(5, 3), c(4, 3), c(3, 3)], // up
            [c(3, 5), c(3, 4), c(3, 3)], // left
            [c(5, 5), c(4, 4), c(3, 3)], // up-left
            [c(3, 5), c(4, 4), c(5, 3)], // down-left
        ]
        for cells in backwards {
            var game = start
            #expect(game.select(cells) == nil, "\(cells)")
            #expect(game == start, "no state change")
        }
        for placement in start.grid.placements {
            var game = start
            #expect(game.select(Array(placement.cells.reversed())) == nil, "a placed word read backwards is ignored")
            #expect(game.misses == 0)
        }
        #expect(WordSearchGrid.directions.count == 4)
        for direction in WordSearchGrid.directions {
            #expect(direction.column > 0 || (direction.row == 1 && direction.column == 0), "words read right, down or diagonally right")
        }
    }

    // MARK: AC3 finish and perfect

    @Test("word-games/24#AC3 finding every word finishes the game; no wrong selection is a perfect game")
    func ac3FinishPerfect() throws {
        var game = try game(seed: 11, size: WordSearchGame.padSize)
        for placement in game.grid.placements.reversed() {
            #expect(!game.isFinished)
            #expect(game.select(placement.cells) == .found(placement.id))
        }
        #expect(game.isFinished && game.isPerfect)
        #expect(game.score == game.clues.count)
        #expect(game.results.count == game.clues.count && game.results.allSatisfy(\.correct))
        #expect(game.results.map(\.wordID) == game.grid.placements.reversed().map(\.id), "results in the order found")
        #expect(game.select(game.grid.placements[0].cells) == nil, "no moves after the end")
    }

    @Test("word-games/24#AC3 a selection that spells no word is a miss, and a game with a miss is not perfect")
    func ac3MissIsNotPerfect() throws {
        var game = try game(seed: 13)
        let miss = try #require(missLine(in: game))
        #expect(game.select(miss) == .miss)
        #expect(game.misses == 1)
        for placement in game.grid.placements { game.select(placement.cells) }
        #expect(game.isFinished && !game.isPerfect)
    }

    /// A straight two-cell line that spells no placed word.
    private func missLine(in game: WordSearchGame) -> [GridCell]? {
        let texts = Set(game.grid.placements.map(\.text))
        for row in 0..<game.grid.size {
            for column in 0..<(game.grid.size - 1) {
                let cells = [GridCell(row: row, column: column), GridCell(row: row, column: column + 1)]
                if !texts.contains(game.grid.text(along: cells)) { return cells }
            }
        }
        return nil
    }

    // MARK: AC4 game record and list

    @Test("word-games/24#AC4 finishing saves one game record with every word; Word Search is in the games list")
    func ac4FinishSavesRecord() throws {
        #expect(WordGame.listed.contains(.wordSearch))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("WORDSEARCH-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true })
        var game = try game(seed: 21)
        #expect(try repo.finishGame(game, id: UUID(), epoch: repo.learningDataEpoch()) == nil, "an unfinished game saves nothing")
        for placement in game.grid.placements { game.select(placement.cells) }
        let record = try #require(try repo.finishGame(game, id: UUID(), epoch: repo.learningDataEpoch()))
        #expect(record.game == .wordSearch && record.perfect && record.score == game.clues.count)
        #expect(Set(record.wordIDs) == Set(game.clues.map(\.wordID)))
        #expect(try repo.gameLog().tally(.wordSearch) == GameTally(finished: 1, perfect: 1))
    }
}
