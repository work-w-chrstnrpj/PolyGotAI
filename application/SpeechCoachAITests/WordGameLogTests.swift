import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #14 (spec #13, ADR-0014): finished word games are saved in the game log and give flat XP; games never grade review cards.
@Suite(.serialized)
struct WordGameLogTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let bank = LexiconBankLoader.bundled
    /// Full credit for one `exercise` (`RewardLedger.credit`), the same as one Lexicon training credit.
    private let gameXP = 10

    private func repository(_ root: URL = FileManager.default.temporaryDirectory.appendingPathComponent("GAMES-\(UUID().uuidString)")) throws -> (LearnerRepository, URL) {
        (try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true }), root)
    }

    @discardableResult
    private func finish(_ repo: LearnerRepository, id: UUID = UUID(), game: WordGame = .gaps, score: Int = 3, perfect: Bool = false,
                        wordIDs: [String] = ["w"]) throws -> GameRecord? {
        try repo.finishGame(id: id, game: game, score: score, perfect: perfect, wordIDs: wordIDs, epoch: repo.learningDataEpoch())
    }

    private func record(_ game: WordGame, perfect: Bool = false, at offset: Int) -> GameRecord {
        GameRecord(id: UUID(), game: game, date: now.addingTimeInterval(Double(offset)), score: offset, perfect: perfect, wordIDs: ["w\(offset)"])
    }

    @Test("word-games/14#AC1 (#14) a finished game saves one game record and credits XP once, even when finish is requested twice")
    func ac1FinishedGameSavesOneRecordAndCreditsXPOnce() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let id = UUID()
        let saved = try #require(try finish(repo, id: id, game: .hangman, score: 7, perfect: true, wordIDs: ["a", "b"]))
        #expect(saved.id == id)
        #expect(saved.game == .hangman)
        #expect(saved.score == 7)
        #expect(saved.perfect)
        #expect(saved.wordIDs == ["a", "b"])
        #expect(saved.date == now)
        #expect(try repo.rewardLedger().xp == gameXP)
        #expect(try finish(repo, id: id, game: .hangman, score: 7, perfect: true, wordIDs: ["a", "b"]) == nil)
        let log = try repo.gameLog()
        #expect(log.records.map(\.id) == [id])
        #expect(log.tally(.hangman) == GameTally(finished: 1, perfect: 1))
        let ledger = try repo.rewardLedger()
        #expect(ledger.xp == gameXP)
        let rows = ledger.transactions.filter { $0.source == WordGameRewards.source(id) }
        #expect(rows.count == 1)
        #expect(rows.first?.reason == WordGameRewards.reason)
        // Awards are evaluated in the same write: the first paid practice badge.
        #expect(ledger.awards.contains { $0.family == "AW-P-01" })
    }

    @Test("word-games/14#AC1 (#14) every finished game gets the same flat XP, with no perfect bonus")
    func ac1EveryFinishedGameGetsFlatXP() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        for perfect in [true, false, true, false] { try #require(try finish(repo, game: .timedQuiz, score: 12, perfect: perfect) != nil) }
        #expect(try repo.rewardLedger().xp == 4 * gameXP)
        #expect(try repo.gameLog().tally(.timedQuiz) == GameTally(finished: 4, perfect: 2))
    }

    @Test("word-games/14#AC1 (#14) a second finish with the same id but a different score or perfect value is ignored")
    func ac1RepeatFinishWithDifferentValuesIsIgnored() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let id = UUID()
        let first = try #require(try finish(repo, id: id, game: .gaps, score: 2, perfect: false))
        #expect(try finish(repo, id: id, game: .gaps, score: 9, perfect: true) == nil)
        #expect(try finish(repo, id: id, game: .hangman, score: 1, perfect: false) == nil)
        let log = try repo.gameLog()
        #expect(log.records == [first])
        #expect(log.tally(.gaps) == GameTally(finished: 1, perfect: 0))
        #expect(log.tally(.hangman) == GameTally())
        #expect(try repo.rewardLedger().xp == gameXP)
    }

    @Test("word-games/14#AC1 (#14) a perfect game is stored only when the game's minimum score is met")
    func ac1PerfectNeedsTheGameMinimum() throws {
        #expect(WordGame.timedQuiz.minimumPerfectScore == 10)
        #expect(WordGame.wordRelay.minimumPerfectScore == 20)
        #expect(WordGame.allCases.filter { $0 != .timedQuiz && $0 != .wordRelay }.allSatisfy { $0.minimumPerfectScore == 0 })
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let cases: [(WordGame, Int, Bool)] = [(.timedQuiz, 9, false), (.timedQuiz, 10, true), (.wordRelay, 19, false), (.wordRelay, 20, true), (.hangman, 0, true)]
        for (game, score, expected) in cases {
            let saved = try #require(try finish(repo, game: game, score: score, perfect: true))
            #expect(saved.perfect == expected, "\(game) at \(score)")
        }
        let log = try repo.gameLog()
        #expect(log.tally(.timedQuiz) == GameTally(finished: 2, perfect: 1))
        #expect(log.tally(.wordRelay) == GameTally(finished: 2, perfect: 1))
        // A game the learner did not finish perfectly is never upgraded.
        #expect(try finish(repo, game: .timedQuiz, score: 30, perfect: false)?.perfect == false)
    }

    @Test("word-games/14#AC1 (#14) a finish from an erased learner-data epoch is refused and saves nothing")
    func ac1StaleEpochIsRefused() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(throws: LearnerStorageError.staleVersion) {
            try repo.finishGame(id: UUID(), game: .gaps, score: 1, perfect: false, wordIDs: [], epoch: UUID())
        }
        #expect(try repo.gameLog() == GameLog())
        #expect(try repo.rewardLedger().xp == 0)
    }

    @Test("word-games/14#AC1 (#14) if the clock moved backward the game is saved without XP")
    func ac1ClockMovedBackSavesGameWithoutXP() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        var stored = try repo.document()
        var ledger = try repo.rewardLedger()
        ledger.clockHighWaterDay = "2099-01-01"
        stored.rewards = ledger
        try repo.write(stored)
        try #require(try finish(repo, game: .wordRelay) != nil)
        #expect(try repo.gameLog().tally(.wordRelay).finished == 1)
        #expect(try repo.rewardLedger().xp == 0)
    }

    @Test("word-games/14#AC1 (#14) a record keeps each word id once, up to the word limit")
    func ac1RecordKeepsUniqueWordIDsUpToTheLimit() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let many = ["a", "a", "b"] + (0..<200).map { "w\($0)" }
        let saved = try #require(try finish(repo, wordIDs: many))
        #expect(saved.wordIDs.count == WordGameRewards.wordLimit)
        #expect(Array(saved.wordIDs.prefix(3)) == ["a", "b", "w0"])
    }

    @Test("word-games/14#AC2 (#14) a quit game leaves the game log and XP unchanged")
    func ac2QuitGameLeavesLogAndXPUnchanged() throws {
        // A quit game calls nothing (spec #13): `finishGame` is the only writer of the game log and of game XP.
        // Proven here by doing the other Lexicon writes a game screen can trigger, then reopening the store.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("GAMES-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let (repo, _) = try repository(root)
        try #require(try finish(repo) != nil)
        let log = try repo.gameLog()
        let gameRows = try repo.rewardLedger().transactions.filter { $0.source.hasPrefix("game/") }
        try repo.recordPracticeRound(enricher: false, perfect: false)
        try repo.startLexiconWords([bank.words[0]], bankVersion: "1")
        repo.close()
        let (reopened, _) = try repository(root)
        #expect(try reopened.gameLog() == log)
        #expect(try reopened.rewardLedger().transactions.filter { $0.source.hasPrefix("game/") } == gameRows)
    }

    @Test("word-games/14#AC3 (#14) a learner document written before the game log loads with an empty game log, without a migration")
    func ac3OlderDocumentLoadsWithEmptyGameLog() throws {
        let older = #"{"preferences":{"background":"creativeAcademy","appearance":"system","coach":"elephantTeacher","countdownEnabled":false},"lessonJourneys":[],"vocabularyEnrollments":[],"vocabularyExposures":[],"customTopics":[],"vocabularyRecalls":[],"reviewCards":[],"senseCredits":[]}"#
        let document = try JSONDecoder().decode(LearnerRepository.LearnerDocument.self, from: Data(older.utf8))
        #expect(document.games == nil)
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try repo.gameLog() == GameLog())
        try #require(try finish(repo, game: .crossword) != nil)
        let encoded = try JSONEncoder().encode(try repo.document())
        let decoded = try JSONDecoder().decode(LearnerRepository.LearnerDocument.self, from: encoded)
        #expect(decoded.games == (try repo.gameLog()))
    }

    @Test("word-games/14#AC3 (#14) a game record with an unknown game is skipped and the rest of the document still loads")
    func ac3UnknownGameRecordIsSkipped() throws {
        let known = UUID().uuidString, unknown = UUID().uuidString
        let games = #"{"records":[{"id":"\#(known)","game":"hangman","date":0,"score":4,"perfect":false,"wordIDs":["a"]},"# +
            #"{"id":"\#(unknown)","game":"futureGame","date":1,"score":9,"perfect":true,"wordIDs":[]}],"# +
            #""tallies":{"hangman":{"finished":3,"perfect":1},"futureGame":{"finished":2,"perfect":2}}}"#
        let json = #"{"preferences":{"background":"creativeAcademy","appearance":"system","coach":"elephantTeacher","countdownEnabled":false},"reviewCards":[],"games":"# + games + "}"
        let document = try JSONDecoder().decode(LearnerRepository.LearnerDocument.self, from: Data(json.utf8))
        let log = try #require(document.games)
        #expect(log.records.map(\.id.uuidString) == [known])
        #expect(log.tally(.hangman) == GameTally(finished: 3, perfect: 1))
        #expect(log.tallies["futureGame"] == GameTally(finished: 2, perfect: 2))   // Kept, so a newer build still counts it.
        #expect(document.preferences.coach == .elephantTeacher)
    }

    @Test("word-games/14#AC4 (#14) after 1,005 finished games the log keeps the 1,000 newest records and the lifetime counts read 1,005")
    func ac4LogKeepsNewestThousandAndLifetimeCounts() throws {
        var log = GameLog()
        let records = (0..<1_005).map { record(.wordSearch, perfect: $0.isMultiple(of: 5), at: $0) }
        for item in records { let saved = log.record(item); #expect(saved) }
        #expect(GameLog.recordLimit == 1_000)
        #expect(log.records.count == 1_000)
        #expect(log.records.map(\.id) == records.suffix(1_000).map(\.id))
        #expect(log.tally(.wordSearch) == GameTally(finished: 1_005, perfect: 201))
        #expect(log.tally(.crossword) == GameTally())
        let repeated = log.record(records[1_004])
        #expect(!repeated)
        #expect(log.tally(.wordSearch).finished == 1_005)
    }

    @Test("word-games/14#AC4 (#14) the repository applies the cap, keeps counting past it, and never pays a dropped game twice")
    func ac4RepositoryKeepsCountingPastTheCap() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let first = UUID()
        try #require(try finish(repo, id: first, game: .challenge) != nil)
        var stored = try repo.document()
        var log = try repo.gameLog()
        for index in 1..<1_000 { log.record(record(.challenge, at: index)) }
        stored.games = log
        try repo.write(stored)
        let newest = try #require(try finish(repo, game: .challenge, score: 9))
        let saved = try repo.gameLog()
        #expect(saved.records.count == 1_000)
        #expect(saved.records.last == newest)
        #expect(!saved.records.contains { $0.id == first })
        #expect(saved.tally(.challenge).finished == 1_001)
        let xp = try repo.rewardLedger().xp
        #expect(try finish(repo, id: first, game: .challenge) == nil)   // Dropped from the log, still paid only once.
        #expect(try repo.rewardLedger().xp == xp)
    }

    @Test("word-games/14#AC5 (#14) finishing a game leaves every review card unchanged")
    func ac5FinishingAGameLeavesReviewCardsUnchanged() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let words = Array(bank.words.prefix(3))
        let cards = try repo.startLexiconWords(words, bankVersion: "1")
        _ = try repo.recordVocabularyRecall(card: cards[0], rating: .good, draft: RecallDraft(revealed: true))
        let before = try repo.document()
        try #require(try finish(repo, wordIDs: words.map(\.id)) != nil)
        let after = try repo.document()
        #expect(after.reviewCards == before.reviewCards)
        #expect(after.vocabularyEnrollments == before.vocabularyEnrollments)
        #expect(after.vocabularyRecalls == before.vocabularyRecalls)
        #expect(after.senseCredits == before.senseCredits)
        #expect(after.lexicon == before.lexicon)
    }

    @Test("word-games/14#AC6 (#14) the data-model docs describe the game log")
    func ac6DataModelDocsDescribeTheGameLog() throws {
        let doc = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../docs/database/data-model.md").standardizedFileURL
        let text = try String(contentsOf: doc, encoding: .utf8)
        for phrase in ["games: GameLog?", "decodeIfPresent", "1,000", "finishGame", "GameTally", "A quit game calls nothing"] {
            #expect(text.contains(phrase), "data-model.md should mention \(phrase)")
        }
    }
}
