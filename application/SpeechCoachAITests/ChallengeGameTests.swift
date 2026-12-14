import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #21 (spec #13, ADR-0014): Challenge, ten mixed questions with three lives.
/// Game rules are pure values driven by moves and a seeded generator. Synthetic data and isolated stores only.
@Suite(.serialized)
struct ChallengeGameTests {
    private let bank = LexiconBankLoader.bundled
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    private func repository() throws -> (LearnerRepository, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("CHALLENGE-\(UUID().uuidString)")
        return (try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true }), root)
    }

    private func game(seed: UInt64 = 3, rank: String = "A1") throws -> ChallengeGame {
        var generator = Seeded(state: seed)
        let picker = WordGamePicker(bank: bank, enrollments: [], rank: rank)
        let words = picker.words(for: .challenge, count: ChallengeGame.poolSize, using: &generator)
        return try #require(ChallengeGame(words: words, bank: bank, using: &generator))
    }

    private func wrongChoice(_ item: ChallengeGame.Item) throws -> String {
        try #require(item.choices.first { LexiconKey.normalize($0) != LexiconKey.normalize(item.answer) })
    }

    // MARK: AC1 questions

    @Test("word-games/21#AC1 (#21) a game has 10 questions using all four kinds, on 10 different words")
    func ac1TenQuestionsAllFourKinds() throws {
        for seed in UInt64(1)...20 {
            for rank in ["A1", "B2"] {
                let challenge = try game(seed: seed, rank: rank)
                #expect(challenge.items.count == ChallengeGame.questionCount)
                #expect(Set(challenge.items.map(\.kind)) == Set(ChallengeGame.Kind.allCases), "seed \(seed) \(rank)")
                #expect(Set(challenge.items.map(\.wordID)).count == ChallengeGame.questionCount, "each word once")
            }
        }
    }

    @Test("word-games/21#AC1 (#21) each question is picked only from a word that has the field its kind needs")
    func ac1OnlyWordsWithTheNeededField() throws {
        for seed in UInt64(1)...10 {
            let challenge = try game(seed: seed)
            for item in challenge.items {
                let word = try #require(bank.word(id: item.wordID))
                #expect(item.kind.canAsk(word), "\(item.wordID) \(item.kind)")
                #expect(WordGame.challenge.canUse(word))
                let answer = LexiconKey.normalize(item.answer)
                switch item.kind {
                case .meaning: #expect(answer == LexiconKey.normalize(word.lemma))
                case .synonym: #expect(word.synonyms.map(LexiconKey.normalize).contains(answer))
                case .antonym: #expect(word.antonyms.map(LexiconKey.normalize).contains(answer))
                case .gap: #expect(word.parsedExamples.map { LexiconKey.normalize($0.form) }.contains(answer))
                }
                #expect(item.choices.count == 4 && item.choices.contains(item.answer))
                #expect(Set(item.choices.map(LexiconKey.normalize)).count == 4)
                #expect(item.meaning == word.meaning && item.lemma == word.lemma)
            }
        }
    }

    @Test("word-games/21#AC1 (#21) a word missing a kind's field is never asked that kind, and no game starts without all four kinds")
    func ac1FieldlessWordsAndShortPools() throws {
        let plain = bank.words.filter { $0.synonyms.isEmpty && $0.antonyms.isEmpty }
        #expect(plain.count >= 10)
        var generator = Seeded(state: 1)
        #expect(ChallengeGame(words: plain, bank: bank, using: &generator) == nil, "no synonym or antonym word: no game")
        #expect(ChallengeGame(words: Array(bank.words.prefix(9)), bank: bank, using: &generator) == nil, "a game starts only with 10 questions")
        let bare = LexiconWord(lemma: "zzq", pos: "noun", meaning: "a test thing", examples: [], wrong: [])
        #expect(!ChallengeGame.Kind.gap.canAsk(bare) && !ChallengeGame.Kind.synonym.canAsk(bare) && !ChallengeGame.Kind.antonym.canAsk(bare))
        #expect(ChallengeGame.Kind.meaning.canAsk(bare))
        let giveaway = LexiconWord(lemma: "run", pos: "verb", meaning: "to run fast", examples: [], wrong: [])
        #expect(!ChallengeGame.Kind.meaning.canAsk(giveaway), "a meaning that names the word is not asked")
        #expect(!WordGame.challenge.canUse(giveaway))
    }

    @Test("word-games/21#AC1 (#21) the same seed gives the same game")
    func ac1Seeded() throws {
        #expect(try game(seed: 42) == game(seed: 42))
        #expect(try game(seed: 42) != game(seed: 43))
    }

    // MARK: AC2 lives

    @Test("word-games/21#AC2 (#21) each wrong answer costs one life, and at 0 lives the game ends finished, not quit")
    func ac2LivesAndGameOver() throws {
        var challenge = try game()
        #expect(challenge.livesLeft == ChallengeGame.lives && ChallengeGame.lives == 3)
        let first = try #require(challenge.current)
        #expect(challenge.answer(first.answer) == .right)
        #expect(challenge.livesLeft == 3, "a right answer costs nothing")
        #expect(challenge.answer(first.answer) == nil, "one answer per question")
        challenge.advance()
        for expected in [2, 1] {
            #expect(challenge.answer(try wrongChoice(try #require(challenge.current))) == .wrong)
            #expect(challenge.livesLeft == expected)
            #expect(!challenge.isFinished)
            challenge.advance()
        }
        #expect(challenge.answer(try wrongChoice(try #require(challenge.current))) == .wrong)
        #expect(challenge.livesLeft == 0)
        #expect(challenge.isFinished, "out of lives is a finished game")
        #expect(challenge.isOutOfLives)
        challenge.advance()
        #expect(challenge.position == 3, "the game stays on its last question")
        #expect(challenge.answer(challenge.items[4].answer) == nil, "no move after the game ends")
        #expect(challenge.results.count == 4, "the results list the questions answered")

        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let record = try #require(try repo.finishGame(challenge, id: UUID(), epoch: repo.learningDataEpoch()))
        #expect(record.game == .challenge && record.score == 1 && !record.perfect)
        #expect(try repo.gameLog().tally(.challenge) == GameTally(finished: 1, perfect: 0))
    }

    // MARK: AC3 score and perfect

    @Test("word-games/21#AC3 (#21) the score is the number of correct answers")
    func ac3ScoreIsCorrectAnswers() throws {
        var challenge = try game(seed: 8)
        for index in 0..<ChallengeGame.questionCount {
            let item = try #require(challenge.current)
            challenge.answer(index == 2 || index == 7 ? try wrongChoice(item) : item.answer)
            #expect(challenge.score == challenge.results.filter(\.correct).count)
            challenge.advance()
        }
        #expect(challenge.isFinished && !challenge.isOutOfLives && challenge.livesLeft == 1)
        #expect(challenge.score == 8)
        #expect(!challenge.isPerfect)
        #expect(challenge.results.filter { !$0.correct }.map(\.wordID) == [challenge.items[2].wordID, challenge.items[7].wordID])
    }

    @Test("word-games/21#AC3 (#21) no wrong answer is a perfect game")
    func ac3Perfect() throws {
        var challenge = try game(seed: 5)
        while let item = challenge.current, !challenge.isFinished {
            #expect(!challenge.isPerfect, "not perfect before the end")
            challenge.answer(item.answer.uppercased())
            challenge.advance()
        }
        #expect(challenge.isFinished && challenge.isPerfect)
        #expect(challenge.score == ChallengeGame.questionCount && challenge.livesLeft == ChallengeGame.lives)
    }

    // MARK: AC4 finish, results and the games list

    @Test("word-games/21#AC4 (#21) finishing saves one game record; quitting saves nothing; Challenge is in the games list")
    func ac4FinishSavesAndListed() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        var challenge = try game()
        challenge.answer(challenge.current!.answer); challenge.advance()
        #expect(try repo.finishGame(challenge, id: UUID(), epoch: epoch) == nil, "a quit game is not saved")
        #expect(try repo.gameLog().records.isEmpty)

        while let item = challenge.current, !challenge.isFinished { challenge.answer(item.answer); challenge.advance() }
        let id = UUID()
        let record = try #require(try repo.finishGame(challenge, id: id, epoch: epoch))
        #expect(record.game == .challenge && record.score == 10 && record.perfect)
        #expect(record.wordIDs == challenge.items.map(\.wordID))
        #expect(try repo.finishGame(challenge, id: id, epoch: epoch) == nil, "finish twice saves once")

        #expect(WordGame.listed.contains(.challenge))
        let order = WordGame.allCases
        #expect(WordGame.listed == WordGame.listed.sorted { order.firstIndex(of: $0)! < order.firstIndex(of: $1)! }, "list order")
        #expect(WordGame.challenge.tagline.count <= 40)
    }

    @Test("word-games/21#AC4 (#21) Challenge shows the shared results screen and carries the Lexicon practice marker")
    func ac4ScreenUsesResultsAndPracticeMarker() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../SpeechCoachAI/Features/Games/")
        let source = try String(contentsOf: folder.appendingPathComponent("ChallengeGameView.swift").standardizedFileURL, encoding: .utf8)
        #expect(source.contains(".practiceScreen(area: .lexicon)"))
        #expect(source.contains("WordGameResultsView("))
        #expect(source.contains("finishGame("))
        let list = try String(contentsOf: folder.appendingPathComponent("WordGamesView.swift").standardizedFileURL, encoding: .utf8)
        #expect(list.contains("case .challenge: ChallengeGameView("))
    }
}
