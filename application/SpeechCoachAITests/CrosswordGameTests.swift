import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #25 (spec #13, ADR-0014): the Crossword builder and rules. Pure values driven by moves and a seeded generator.
@Suite
struct CrosswordGameTests {
    private let bank = LexiconBankLoader.bundled

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    private func word(_ lemma: String, _ meaning: String = "A clue.") -> LexiconWord {
        LexiconWord(lemma: lemma, pos: "noun", meaning: meaning, examples: [], wrong: [], id: "test.\(lemma)", groupId: "test")
    }

    private func game(seed: UInt64, rank: String = "A1", pack: String? = nil) -> CrosswordGame? {
        var generator = Seeded(state: seed)
        let picker = WordGamePicker(bank: bank, enrollments: [], rank: rank)
        let words = picker.words(for: .crossword, count: CrosswordGame.candidateCount, pack: pack, using: &generator)
        return CrosswordGame(words: words, using: &generator)
    }

    /// Every check a sound grid needs. Returns the problems found (empty when sound).
    private func problems(_ game: CrosswordGame) -> [String] {
        var issues: [String] = []
        var grid: [CrosswordGame.Cell: Character] = [:]
        var owners: [CrosswordGame.Cell: [String]] = [:]
        for entry in game.entries {
            for (cell, letter) in zip(entry.cells, entry.answer) {
                if !(0..<game.height).contains(cell.row) || !(0..<game.width).contains(cell.column) { issues.append("\(entry.answer) off grid") }
                if let existing = grid[cell], existing != letter { issues.append("crossing at \(cell) disagrees") }
                grid[cell] = letter
                owners[cell, default: []].append(entry.id)
            }
        }
        for entry in game.entries {
            let read = String(entry.cells.compactMap { game.letter(at: $0) })
            if read != entry.answer { issues.append("\(entry.answer) reads \(read)") }
            if !entry.cells.contains(where: { (owners[$0]?.count ?? 0) > 1 }) { issues.append("\(entry.answer) crosses nothing") }
            if owners.values.contains(where: { $0.filter { $0 == entry.id }.count > 1 }) { issues.append("\(entry.answer) overlaps itself") }
        }
        // Every run of two or more letters, across or down, is a placed word: no accidental words.
        let placed = Set(game.entries.map { "\($0.direction.rawValue)\($0.row),\($0.column):\($0.answer)" })
        for direction in CrosswordGame.Direction.allCases {
            let lines = direction == .across ? game.height : game.width
            let length = direction == .across ? game.width : game.height
            for line in 0..<lines {
                var run = ""
                var start = 0
                for step in 0...length {
                    let cell = direction == .across ? CrosswordGame.Cell(row: line, column: step) : CrosswordGame.Cell(row: step, column: line)
                    if step < length, let letter = game.letter(at: cell) {
                        if run.isEmpty { start = step }
                        run.append(letter)
                    } else {
                        if run.count > 1 {
                            let key = direction == .across ? "across\(line),\(start):\(run)" : "down\(start),\(line):\(run)"
                            if !placed.contains(key) { issues.append("stray \(direction) run \(run)") }
                        }
                        run = ""
                    }
                }
            }
        }
        if Set(grid.keys) != Set(game.cells) { issues.append("cell list differs from words") }
        return issues
    }

    // MARK: AC1 builder

    @Test("word-games/25#AC1 (#25) over 500 seeds every word reads correctly, crossings agree and every word crosses another")
    func ac1PropertyOver500Seeds() {
        var built = 0
        for seed in 1...500 {
            let rank = ["A1", "A2", "B1", "B2", "C1", "C2"][seed % 6]
            guard let game = game(seed: UInt64(seed), rank: rank) else { Issue.record("seed \(seed) built no crossword"); continue }
            built += 1
            #expect((CrosswordGame.minWords...CrosswordGame.maxWords).contains(game.entries.count), "seed \(seed): 5–8 words")
            #expect(game.width <= CrosswordGame.maxSize && game.height <= CrosswordGame.maxSize, "seed \(seed): small grid")
            #expect(Set(game.entries.map(\.answer)).count == game.entries.count, "seed \(seed): no word twice")
            let issues = problems(game)
            #expect(issues.isEmpty, "seed \(seed): \(issues)")
        }
        #expect(built == 500)
    }

    @Test("word-games/25#AC1 (#25) every field pack builds a sound crossword too")
    func ac1FieldPacks() {
        for (index, pack) in bank.groups.filter(\.isField).enumerated() {
            guard let game = game(seed: UInt64(index + 7), pack: pack.id) else { continue }
            #expect(problems(game).isEmpty, "\(pack.id)")
        }
    }

    @Test("word-games/25#AC1 (#25) words that don't fit are dropped: no shared letter, too long, not letters only")
    func ac1DropsWordsThatDontFit() throws {
        let words = ["planet", "garden", "lemon", "orange", "teacher", "window", "zzz", "extraordinarily", "ice cream", "o'clock", "river"].map { word($0) }
        var generator = Seeded(state: 42)
        let game = try #require(CrosswordGame(words: words, using: &generator))
        let answers = Set(game.entries.map(\.answer))
        #expect(!answers.contains("ZZZ"), "a word with no shared letter is dropped")
        #expect(!answers.contains("EXTRAORDINARILY"), "a word longer than the grid is dropped")
        #expect(!answers.contains { $0.contains(" ") || $0.contains("'") }, "letters only")
        #expect(game.entries.count >= CrosswordGame.minWords)
        #expect(problems(game).isEmpty)
    }

    @Test("word-games/25#AC1 (#25) no crossword when fewer than five words fit")
    func ac1TooFewWords() {
        var generator = Seeded(state: 1)
        #expect(CrosswordGame(words: ["cat", "dog", "sun", "zzz"].map { word($0) }, using: &generator) == nil)
    }

    @Test("word-games/25#AC1 (#25) the same seed builds the same crossword")
    func ac1Seeded() {
        #expect(game(seed: 99) == game(seed: 99))
    }

    @Test("word-games/25#AC1 (#25) clues are meanings, numbered in reading order, across before down")
    func ac1Clues() throws {
        let game = try #require(game(seed: 5))
        let numbers = Dictionary(game.entries.map { (Cell(row: $0.row, column: $0.column), $0.number) }, uniquingKeysWith: { first, _ in first })
        let starts = numbers.keys.sorted { ($0.row, $0.column) < ($1.row, $1.column) }
        #expect(starts.map { numbers[$0]! } == Array(1...starts.count), "one number per start cell, in reading order")
        let across = game.entries.filter { $0.direction == .across }
        let down = game.entries.filter { $0.direction == .down }
        #expect(game.entries == across + down)
        #expect(across.map(\.number) == across.map(\.number).sorted() && down.map(\.number) == down.map(\.number).sorted())
        for entry in game.entries {
            let source = try #require(bank.word(id: entry.wordID))
            #expect(entry.meaning == source.meaning && entry.answer == source.lemma.uppercased())
        }
        #expect(!game.entries.contains { $0.meaning.lowercased().contains($0.answer.lowercased()) }, "a clue never gives its word away")
    }

    private typealias Cell = CrosswordGame.Cell

    @Test("word-games/25#AC1 (#25) Crossword uses only single words of letters whose meaning doesn't name them")
    func ac1CanUse() {
        #expect(WordGame.crossword.canUse(word("planet", "A large body in space.")))
        #expect(!WordGame.crossword.canUse(word("ice cream")))
        #expect(!WordGame.crossword.canUse(word("o'clock")))
        #expect(!WordGame.crossword.canUse(word("go")))
        #expect(!WordGame.crossword.canUse(word("glass", "A container made of glass.")))
    }

    // MARK: AC2 clues and entry

    @Test("word-games/25#AC2 (#25) a clue's cells are its word's cells, and the word's letters show only once solved")
    func ac2ClueCells() throws {
        var game = try #require(game(seed: 8))
        let entry = game.entries[0]
        #expect(entry.cells.count == entry.answer.count)
        #expect(game.entries(at: entry.cells[0]).contains(entry))
        #expect(entry.cells.allSatisfy { game.shown(at: $0) == nil })
        #expect(game.enter(entry.answer.lowercased(), for: entry.id) == .right)
        #expect(game.isSolved(entry.id))
        #expect(zip(entry.cells, entry.answer).allSatisfy { game.shown(at: $0) == $1 })
    }

    @Test("word-games/25#AC2 (#25) checking ignores case, spaces and dictation punctuation; a wrong word is not solved")
    func ac2Checking() throws {
        var game = try #require(game(seed: 9))
        let entry = game.entries[1]
        #expect(game.enter("   ", for: entry.id) == nil, "blank is no move")
        #expect(game.enter("qqqq", for: entry.id) == .wrong)
        #expect(!game.isSolved(entry.id))
        let spoken = entry.answer.prefix(1) + entry.answer.dropFirst().lowercased() + "."
        #expect(game.enter(String(spoken), for: entry.id) == .right)
        #expect(game.enter(entry.answer, for: entry.id) == nil, "a solved word takes no more entries")
        #expect(game.enter(entry.answer, for: "missing") == nil)
    }

    // MARK: AC3 finishing and perfect

    @Test("word-games/25#AC3 (#25) solving every word finishes the game, and no wrong entry is a perfect game")
    func ac3PerfectGame() throws {
        var game = try #require(game(seed: 12))
        for entry in game.entries.dropLast() { game.enter(entry.answer, for: entry.id) }
        #expect(!game.isFinished)
        game.enter(game.entries.last!.answer, for: game.entries.last!.id)
        #expect(game.isFinished && game.isPerfect)
        #expect(game.score == game.entries.count)
        #expect(game.results.allSatisfy(\.correct) && game.results.map(\.wordID) == game.entries.map(\.wordID))
    }

    @Test("word-games/25#AC3 (#25) one wrong entry or a shown word is not a perfect game, and that word is missed")
    func ac3NotPerfect() throws {
        var game = try #require(game(seed: 13))
        let first = game.entries[0], second = game.entries[1]
        game.enter("wrong", for: first.id)
        game.reveal(second.id)
        #expect(game.reveal(second.id) == false, "showing twice is no move")
        for entry in game.entries { game.enter(entry.answer, for: entry.id) }
        #expect(game.isFinished && !game.isPerfect)
        #expect(game.score == game.entries.count - 2)
        #expect(Set(game.missed.map(\.wordID)) == [first.wordID, second.wordID])
        #expect(second.cells.allSatisfy { game.shown(at: $0) != nil }, "a shown word fills its cells")
    }

    @Test("word-games/25#AC3 (#25) no moves after the game is finished")
    func ac3NoMovesAfterFinish() throws {
        var game = try #require(game(seed: 14))
        for entry in game.entries { game.reveal(entry.id) }
        #expect(game.isFinished && game.score == 0)
        #expect(game.enter("x", for: game.entries[0].id) == nil)
    }

    // MARK: AC4 listing and saving

    @Test("word-games/25#AC4 (#25) Crossword is in the games list")
    func ac4Listed() {
        #expect(WordGame.listed.contains(.crossword))
    }

    @Test("word-games/25#AC4 (#25) finishing saves one game record with every word")
    func ac4FinishSaves() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("CROSSWORD-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LearnerRepository(root: root, now: { Date(timeIntervalSince1970: 1_800_000_000) }, uptime: { 0 },
                                               protectedDataAvailable: { true })
        var game = try #require(game(seed: 15))
        for entry in game.entries { game.enter(entry.answer, for: entry.id) }
        try repository.finishGame(game, id: UUID(), epoch: repository.learningDataEpoch())
        let log = try repository.gameLog()
        #expect(log.records.count == 1)
        #expect(log.records.first?.game == .crossword && log.records.first?.perfect == true)
        #expect(log.records.first?.wordIDs == game.entries.map(\.wordID))
    }
}
