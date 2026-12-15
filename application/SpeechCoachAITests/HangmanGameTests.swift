import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #17 (spec #13, ADR-0014): the Hangman word game. Rules are a pure value driven by letter guesses; the word comes
/// from the shared word picker with a seeded generator. Synthetic data and isolated stores only.
@Suite(.serialized)
struct HangmanGameTests {
    private let bank = LexiconBankLoader.bundled
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    private func game(seed: UInt64 = 3, rank: String = "A1") throws -> HangmanGame {
        var generator = Seeded(state: seed)
        let words = WordGamePicker(bank: bank, enrollments: [], rank: rank).words(for: .hangman, count: 1, using: &generator)
        return try #require(HangmanGame(words: words))
    }

    private func word(_ lemma: String, meaning: String = "a thing to test with") -> LexiconWord {
        LexiconWord(lemma: lemma, pos: "noun", meaning: meaning, examples: [], wrong: [], id: "test.\(lemma)", groupId: "test")
    }

    /// Letters not in the answer, for misses.
    private func wrongLetters(_ game: HangmanGame) -> [Character] { HangmanGame.letters.filter { !game.answer.contains($0) } }

    // MARK: AC1 meaning shown, letters revealed, the whole word wins

    @Test("word-games/17#AC1 (#17) the meaning is shown and the word starts hidden")
    func ac1MeaningAndHiddenWord() throws {
        for seed in UInt64(1)...20 {
            let hangman = try game(seed: seed)
            let source = try #require(bank.word(id: hangman.wordID))
            #expect(hangman.meaning == source.meaning && hangman.lemma == source.lemma)
            #expect(!LexiconPracticeBuilder.mentions(hangman.meaning, hangman.lemma), "the meaning never gives the word away")
            #expect(hangman.slots.count == hangman.answer.count && hangman.slots.allSatisfy { $0 == nil })
            #expect(HangmanGame.lengths.contains(hangman.answer.count))
        }
        #expect(HangmanGame(words: [word("ice cream"), word("x"), word("run", meaning: "to run fast")]) == nil, "only plain words that fit")
    }

    @Test("word-games/17#AC1 (#17) a right letter reveals every place it is in; guessing the whole word wins")
    func ac1RevealAndWin() throws {
        var hangman = try #require(HangmanGame(words: [word("letter")]))
        #expect(hangman.guess("T") == .hit, "any case")
        #expect(hangman.slots == [nil, nil, "t", "t", nil, nil])
        #expect(!hangman.isFinished)
        for letter in "ler" { hangman.guess(letter) }
        #expect(hangman.isWon && hangman.isFinished && hangman.score == 1)
        #expect(hangman.guess("z") == nil, "no move once the game is over")
        #expect(hangman.results == [WordGameResultRow(wordID: "test.letter", lemma: "letter", meaning: "a thing to test with", correct: true)])
    }

    @Test("word-games/17#AC1 (#17) the same seed gives the same word")
    func ac1Seeded() throws {
        #expect(try game(seed: 42) == game(seed: 42))
        #expect(try Set((UInt64(1)...10).map { try game(seed: $0).wordID }).count > 1)
    }

    // MARK: AC2 misses

    @Test("word-games/17#AC2 (#17) each wrong new letter is one miss; a letter already guessed is not a miss")
    func ac2Misses() throws {
        var hangman = try #require(HangmanGame(words: [word("letter")]))
        #expect(hangman.guess("a") == .miss)
        #expect(hangman.misses == 1)
        #expect(hangman.guess("a") == .repeated)
        #expect(hangman.guess("A") == .repeated)
        #expect(hangman.misses == 1, "a repeated wrong letter is not a miss")
        hangman.guess("e")
        #expect(hangman.guess("e") == .repeated)
        #expect(hangman.misses == 1, "a repeated right letter is not a miss")
        #expect(hangman.guess("7") == nil && hangman.guess(" ") == nil, "only letters are moves")
        #expect(hangman.misses == 1)
    }

    @Test("word-games/17#AC2 (#17) six misses end the game, lost, and the word is missed in the results")
    func ac2SixMissesEnd() throws {
        var hangman = try game()
        let wrong = wrongLetters(hangman)
        for (index, letter) in wrong.prefix(5).enumerated() {
            #expect(hangman.guess(letter) == .miss)
            #expect(hangman.misses == index + 1 && !hangman.isFinished)
        }
        #expect(hangman.guess(wrong[5]) == .miss)
        #expect(hangman.isLost && hangman.isFinished && !hangman.isWon)
        #expect(hangman.score == 0 && !hangman.isPerfect)
        #expect(hangman.guess(hangman.answer.first!) == nil, "no move after the sixth miss")
        #expect(hangman.results.map(\.correct) == [false])
        #expect(hangman.missed.map(\.wordID) == [hangman.wordID])
    }

    // MARK: AC3 balloon

    @Test("word-games/17#AC3 (#17) the balloon has 6 steps and loses one per miss, never per repeat")
    func ac3BalloonSteps() throws {
        var hangman = try game()
        #expect(HangmanGame.missLimit == 6)
        #expect(hangman.airLeft == 6)
        let wrong = wrongLetters(hangman)
        for (index, letter) in wrong.prefix(6).enumerated() {
            hangman.guess(letter); hangman.guess(letter)
            #expect(hangman.airLeft == 5 - index)
        }
        #expect(hangman.airLeft == 0)
    }

    @Test("word-games/17#AC3 (#17) the balloon is described for VoiceOver at every step")
    func ac3BalloonDescription() throws {
        let descriptions = (0...6).map(HangmanBalloon.description(air:))
        #expect(Set(descriptions).count == 7)
        #expect(descriptions[6] == "Balloon, 6 of 6 steps of air left")
        #expect(descriptions[0] == "Balloon, out of air")
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../SpeechCoachAI/Features/Games/HangmanGameView.swift").standardizedFileURL
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains(".accessibilityLabel(Self.description(air: air))"))
        #expect(!source.lowercased().contains("gallows") && !source.contains("person"), "no person or gallows")
    }

    // MARK: AC4 perfect, record, results, listed

    @Test("word-games/17#AC4 (#17) a win with no miss is perfect; a win with a miss is not")
    func ac4Perfect() throws {
        var clean = try game()
        for letter in Set(clean.answer) { clean.guess(letter) }
        #expect(clean.isWon && clean.isPerfect)

        var oneMiss = try game()
        oneMiss.guess(wrongLetters(oneMiss)[0])
        for letter in Set(oneMiss.answer) { oneMiss.guess(letter) }
        #expect(oneMiss.isWon && !oneMiss.isPerfect)
    }

    @Test("word-games/17#AC4 (#17) finishing saves one game record through the game log; quitting saves nothing")
    func ac4FinishAndQuit() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HANGMAN-\(UUID().uuidString)")
        let repo = try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true })
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        var hangman = try game()
        hangman.guess(hangman.answer.first!)
        #expect(try repo.finishGame(hangman, id: UUID(), epoch: epoch) == nil, "a quit game is not saved")
        #expect(try repo.gameLog().records.isEmpty)

        for letter in Set(hangman.answer) { hangman.guess(letter) }
        let id = UUID()
        let record = try #require(try repo.finishGame(hangman, id: id, epoch: epoch))
        #expect(record.game == .hangman && record.score == 1 && record.perfect)
        #expect(record.wordIDs == [hangman.wordID])
        #expect(try repo.finishGame(hangman, id: id, epoch: epoch) == nil, "finish twice saves once")
        #expect(try repo.gameLog().tally(.hangman) == GameTally(finished: 1, perfect: 1))
    }

    @Test("word-games/17#AC4 (#17) Hangman is in the games list, after Gaps' list order, and its screen carries the practice marker and results")
    func ac4ListedAndScreen() throws {
        #expect(WordGame.listed.contains(.hangman))
        let order = WordGame.allCases
        #expect(WordGame.listed == order.filter(WordGame.listed.contains), "list order follows the catalog")
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../SpeechCoachAI/Features/Games/HangmanGameView.swift").standardizedFileURL
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains(".practiceScreen(area: .lexicon)"))
        #expect(source.contains("WordGameResultsView("))
        #expect(!source.contains("TextField"), "letter buttons only, so no typing field needs dictation")
    }

    @Test("word-games/17#AC4 (#17) a new A1 learner can always start Hangman")
    func ac4NewLearnerCanStart() throws {
        for seed in UInt64(1)...30 { _ = try game(seed: seed) }
        #expect(bank.words.filter(HangmanGame.canUse).count > 100)
    }
}
