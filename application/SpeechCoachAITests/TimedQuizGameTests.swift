import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #16 (spec #13, ADR-0014): Timed Quiz. A meaning and four word choices, 60 seconds, up to 30 words.
/// The rules take the elapsed time with every move, so tests drive the clock by hand. Synthetic data and isolated stores only.
@Suite(.serialized)
struct TimedQuizGameTests {
    private let bank = LexiconBankLoader.bundled
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    /// A hand-driven clock: the time since the game started.
    private struct ManualClock {
        var elapsed: Duration = .zero
        mutating func advance(_ step: Duration) { elapsed += step }
    }

    private func repository() throws -> (LearnerRepository, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("QUIZ-\(UUID().uuidString)")
        return (try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true }), root)
    }

    private func game(seed: UInt64 = 3, rank: String = "A1") throws -> TimedQuizGame {
        var generator = Seeded(state: seed)
        let picker = WordGamePicker(bank: bank, enrollments: [], rank: rank)
        let words = picker.words(for: .timedQuiz, count: TimedQuizGame.pickCount, using: &generator)
        return try #require(TimedQuizGame(words: words, bank: bank, using: &generator))
    }

    private func wrongChoice(_ item: TimedQuizGame.Item) throws -> String {
        try #require(item.choices.first { $0 != item.answer })
    }

    // MARK: AC1 60 seconds

    @Test("word-games/16#AC1 (#16) the game ends at 60 seconds on the injected clock, not before")
    func ac1EndsAtSixtySeconds() throws {
        var quiz = try game()
        var clock = ManualClock()
        #expect(TimedQuizGame.duration == .seconds(60))
        #expect(quiz.remaining(at: clock.elapsed) == .seconds(60))
        for _ in 0..<5 {
            clock.advance(.seconds(5))
            let item = try #require(quiz.current)
            #expect(quiz.answer(item.answer, at: clock.elapsed) == .right)
            quiz.advance()
        }
        #expect(quiz.remaining(at: clock.elapsed) == .seconds(35))
        clock.advance(.milliseconds(34_999))
        quiz.tick(at: clock.elapsed)
        #expect(!quiz.isFinished, "59.999 s: still playing")
        clock.advance(.milliseconds(1))
        quiz.tick(at: clock.elapsed)
        #expect(quiz.isFinished && quiz.isTimeUp, "60 s: the game ends")
        #expect(quiz.remaining(at: clock.elapsed) == .zero)
        #expect(quiz.current == nil)
        #expect(quiz.score == 5)
    }

    @Test("word-games/16#AC1 (#16) an answer after time is up does not count")
    func ac1LateAnswerDoesNotCount() throws {
        var quiz = try game()
        let item = try #require(quiz.current)
        #expect(quiz.answer(item.answer, at: .seconds(61)) == nil)
        #expect(quiz.isFinished && quiz.score == 0)
        #expect(quiz.results.isEmpty, "the word on screen when time ran out was not met")
    }

    @Test("word-games/16#AC1 (#16) answering all 30 words before 60 seconds also ends the game")
    func ac1AllWordsEndEarly() throws {
        var quiz = try game()
        var clock = ManualClock()
        #expect(quiz.items.count == TimedQuizGame.wordCount)
        while let item = quiz.current {
            clock.advance(.seconds(1))
            quiz.answer(item.answer, at: clock.elapsed)
            quiz.advance()
        }
        #expect(quiz.isFinished && !quiz.isTimeUp)
        #expect(quiz.score == 30)
    }

    @Test("word-games/16#AC1 (#16) a new A1 learner gets a full game of 30 words")
    func ac1NewLearnerCanStart() throws {
        for seed in UInt64(1)...300 {
            #expect(try game(seed: seed).items.count == TimedQuizGame.wordCount)
        }
        let repeated = Dictionary(grouping: bank.words, by: { LexiconKey.normalize($0.lemma) }).values.first { $0.count > 1 }
        let pair = try #require(repeated, "the bank has a spelling under two ids")
        var spare = Seeded(state: 2)
        let picked = WordGamePicker(bank: bank, enrollments: [], rank: "A1").words(for: .timedQuiz, count: 39, using: &spare)
        let words = Array(pair.prefix(2)) + picked.filter { !pair.map(\.id).contains($0.id) }
        let quiz = try #require(TimedQuizGame(words: words, bank: bank, using: &spare), "a repeated spelling is skipped, not fatal")
        #expect(quiz.items.filter { LexiconKey.normalize($0.answer) == LexiconKey.normalize(pair[0].lemma) }.count == 1)
        var generator = Seeded(state: 1)
        #expect(TimedQuizGame(words: Array(bank.words.prefix(29)), bank: bank, using: &generator) == nil,
                "a game starts only with its full count")
    }

    // MARK: AC2 meaning and four choices

    @Test("word-games/16#AC2 (#16) each item shows one meaning and four distinct word choices, one of them right")
    func ac2MeaningAndChoices() throws {
        for seed in UInt64(1)...5 {
            let quiz = try game(seed: seed)
            #expect(Set(quiz.items.map { LexiconKey.normalize($0.answer) }).count == quiz.items.count, "no word twice")
            for item in quiz.items {
                let word = try #require(bank.word(id: item.wordID))
                #expect(item.meaning == word.meaning && !item.meaning.isEmpty)
                #expect(item.answer == word.lemma)
                #expect(item.choices.count == 4)
                #expect(item.choices.filter { $0 == item.answer }.count == 1, "exactly one right choice")
                #expect(Set(item.choices.map(LexiconKey.normalize)).count == 4)
                for choice in item.choices where choice != item.answer {
                    let other = bank.words.filter { LexiconKey.normalize($0.lemma) == LexiconKey.normalize(choice) }
                    #expect(!other.isEmpty && other.allSatisfy { $0.meaning != item.meaning }, "a wrong choice never fits the meaning")
                }
            }
        }
    }

    @Test("word-games/16#AC2 (#16) right or wrong is known within 0.3 s of the answer, before the next item")
    func ac2FeedbackWithinBudget() throws {
        var quiz = try game()
        let clock = ContinuousClock()
        var slowest = Duration.zero
        var index = 0
        while let item = quiz.current {
            let choice = index.isMultiple(of: 2) ? item.answer : try wrongChoice(item)
            let start = clock.now
            let outcome = quiz.answer(choice, at: .seconds(1))
            slowest = max(slowest, clock.now - start)
            #expect(outcome == (index.isMultiple(of: 2) ? .right : .wrong))
            #expect(quiz.lastOutcome == outcome, "the outcome shows before the next item")
            #expect(quiz.answer(item.answer, at: .seconds(1)) == nil, "one answer per item")
            quiz.advance()
            index += 1
        }
        #expect(slowest < .milliseconds(300))
    }

    @Test("word-games/16#AC2 (#16) the same seed gives the same game")
    func ac2Seeded() throws {
        #expect(try game(seed: 42) == game(seed: 42))
        #expect(try game(seed: 42) != game(seed: 43))
    }

    // MARK: AC3 score and perfect

    @Test("word-games/16#AC3 (#16) the score is the number of correct answers")
    func ac3Score() throws {
        var quiz = try game()
        for index in 0..<12 {
            let item = try #require(quiz.current)
            quiz.answer(index % 4 == 0 ? try wrongChoice(item) : item.answer, at: .seconds(Double(index)))
            quiz.advance()
        }
        quiz.tick(at: .seconds(60))
        #expect(quiz.score == 9)
        #expect(quiz.results.count == 12)
        #expect(quiz.results.filter(\.correct).count == 9)
        #expect(quiz.missed.count == 3)
        #expect(!quiz.isPerfect, "a wrong answer is never perfect")
    }

    @Test("word-games/16#AC3 (#16) perfect needs no wrong answer and at least 10 correct")
    func ac3PerfectBoundary() throws {
        for (right, perfect) in [(9, false), (10, true), (11, true)] {
            var quiz = try game()
            for _ in 0..<right { quiz.answer(quiz.current!.answer, at: .seconds(10)); quiz.advance() }
            #expect(!quiz.isPerfect, "not perfect before the game ends")
            quiz.tick(at: .seconds(60))
            #expect(quiz.score == right)
            #expect(quiz.isPerfect == perfect, "\(right) right with no wrong answer")
        }
        var quiz = try game()
        for _ in 0..<15 { quiz.answer(quiz.current!.answer, at: .seconds(10)); quiz.advance() }
        quiz.answer(try wrongChoice(quiz.current!), at: .seconds(10)); quiz.advance()
        quiz.tick(at: .seconds(60))
        #expect(quiz.score == 15 && !quiz.isPerfect, "one wrong answer spoils a perfect game")
    }

    @Test("word-games/16#AC3 (#16) the saved record keeps the score, and perfect only at 10 or more correct")
    func ac3RecordPerfect() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        for right in [9, 10] {
            var quiz = try game(seed: UInt64(right))
            for _ in 0..<right { quiz.answer(quiz.current!.answer, at: .seconds(5)); quiz.advance() }
            quiz.tick(at: .seconds(60))
            let record = try #require(try repo.finishGame(quiz, id: UUID(), epoch: epoch))
            #expect(record.score == right)
            #expect(record.perfect == (right >= 10))
        }
        #expect(try repo.gameLog().tally(.timedQuiz) == GameTally(finished: 2, perfect: 1))
    }

    // MARK: AC4 finishing, results, games list

    @Test("word-games/16#AC4 (#16) finishing saves one game record with the words met; quitting saves nothing")
    func ac4FinishAndQuit() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        var quiz = try game()
        for second in 1...3 { quiz.answer(quiz.current!.answer, at: .seconds(second)); quiz.advance() }
        #expect(try repo.finishGame(quiz, id: UUID(), epoch: epoch) == nil, "a quit game is not saved")
        #expect(try repo.gameLog().records.isEmpty)

        quiz.answer(try wrongChoice(quiz.current!), at: .seconds(4)); quiz.advance()
        quiz.tick(at: .seconds(60))
        let id = UUID()
        let record = try #require(try repo.finishGame(quiz, id: id, epoch: epoch))
        #expect(record.game == .timedQuiz)
        #expect(record.score == 3 && !record.perfect)
        #expect(record.wordIDs == Array(quiz.items.prefix(4).map(\.wordID)))
        #expect(try repo.finishGame(quiz, id: id, epoch: epoch) == nil, "finish twice saves once")
        #expect(try repo.gameLog().tally(.timedQuiz) == GameTally(finished: 1, perfect: 0))
        #expect(try repo.document().reviewCards.isEmpty, "games never grade review cards")
    }

    @Test("word-games/33#AC4 (#33) time up with no answer is a quit: nothing is saved; one answer counts")
    func issue33ac4IdleTimeUpIsQuit() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        var idle = try game()
        #expect(!idle.hasLearnerMove)
        idle.tick(at: .seconds(60))
        #expect(idle.isFinished && !idle.hasLearnerMove)
        #expect(try repo.finishGame(idle, id: UUID(), epoch: epoch) == nil, "an idle game is not saved")
        #expect(try repo.gameLog().records.isEmpty)

        var one = try game()
        one.answer(try wrongChoice(one.current!), at: .seconds(5))
        #expect(one.hasLearnerMove, "a wrong answer is a move")
        one.tick(at: .seconds(60))
        #expect(try repo.finishGame(one, id: UUID(), epoch: epoch) != nil)
        #expect(try repo.gameLog().tally(.timedQuiz) == GameTally(finished: 1, perfect: 0))
    }

    @Test("word-games/16#AC4 (#16) the results list every word met with its meaning and mark the misses")
    func ac4Results() throws {
        var quiz = try game()
        for index in 0..<6 {
            let item = try #require(quiz.current)
            quiz.answer(index == 2 ? try wrongChoice(item) : item.answer, at: .seconds(index))
            quiz.advance()
        }
        quiz.tick(at: .seconds(60))
        let rows = quiz.results
        #expect(rows.map(\.wordID) == quiz.items.prefix(6).map(\.wordID))
        for row in rows {
            let word = try #require(bank.word(id: row.wordID))
            #expect(row.lemma == word.lemma && row.meaning == word.meaning)
        }
        #expect(quiz.missed.map(\.wordID) == [quiz.items[2].wordID])
    }

    @Test("word-games/16#AC4 (#16) Timed Quiz is in the games list, first, and its badge shows")
    func ac4Listed() throws {
        #expect(WordGame.listed.contains(.timedQuiz))
        #expect(WordGame.listed.first == .timedQuiz, "list order follows the catalog")
        #expect(WordGame.timedQuiz.tagline.count <= 40)
    }

    @Test("word-games/16#AC4 (#16) Timed Quiz and its results carry the Lexicon practice marker")
    func ac4PracticeMarker() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../SpeechCoachAI/Features/Games/TimedQuizGameView.swift").standardizedFileURL
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains(".practiceScreen(area: .lexicon)"))
        #expect(source.contains("WordGameResultsView("), "results are shown inside the marked game screen")
    }
}
