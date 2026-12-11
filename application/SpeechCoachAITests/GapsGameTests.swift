import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #15 (spec #13, ADR-0014): the Games list, the word picker, the Gaps game, its results and Add to training.
/// Game rules are pure values driven by moves and a seeded generator. Synthetic data and isolated stores only.
@Suite(.serialized)
struct GapsGameTests {
    private let bank = LexiconBankLoader.bundled
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    private func repository() throws -> (LearnerRepository, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("GAPS-\(UUID().uuidString)")
        return (try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true }), root)
    }

    private func enrollment(_ word: LexiconWord) -> VocabularyEnrollment {
        LexiconTrainingPlan.enrollment(for: word, bankVersion: "1", now: now)
    }

    private func rankIndex(_ level: String) -> Int { LevelGate.levels.firstIndex(of: level) ?? -1 }

    private func game(seed: UInt64 = 3, rank: String = "A1") throws -> GapsGame {
        var generator = Seeded(state: seed)
        let picker = WordGamePicker(bank: bank, enrollments: [], rank: rank)
        let words = picker.words(for: .gaps, count: GapsGame.wordCount, using: &generator)
        return try #require(GapsGame(words: words, bank: bank, using: &generator))
    }

    // MARK: AC1 games list

    @Test("word-games/15#AC1 (#15) the games list shows only games that work, and Gaps is one of them")
    func ac1GamesListShowsGaps() {
        #expect(WordGame.playable.contains(.gaps))
        #expect(WordGame.playable.allSatisfy { !$0.title.isEmpty && !$0.symbol.isEmpty && !$0.tagline.isEmpty })
        #expect(WordGame.playable.allSatisfy { $0.tagline.count <= 40 }, "one short helper line")
    }

    // MARK: AC2 word picker

    @Test("word-games/15#AC2 (#15) training words come first, then the current Rank, then lower Ranks")
    func ac2PickerOrder() {
        let b1Training = bank.groups.filter { $0.level == "B1" && !$0.isField }.flatMap(\.words).filter { !$0.parsedExamples.isEmpty }.prefix(4)
        var generator = Seeded(state: 11)
        let picker = WordGamePicker(bank: bank, enrollments: b1Training.map(enrollment), rank: "A2")
        let words = picker.words(for: .gaps, count: 200, using: &generator)
        #expect(words.count == 200)
        #expect(Set(words.prefix(4).map(\.id)) == Set(b1Training.map(\.id)), "training words first, even above the Rank")
        let rest = words.dropFirst(4)
        #expect(Set(rest.map(\.id)).count == rest.count, "no word twice")
        let levels = rest.map { rankIndex($0.cefr.isEmpty ? (bank.group(id: $0.groupId)?.level ?? "") : $0.cefr) }
        let groupLevels = rest.map { rankIndex(bank.group(id: $0.groupId)?.level ?? "") }
        #expect(groupLevels.allSatisfy { $0 <= rankIndex("A2") }, "never above the current Rank")
        let firstLower = groupLevels.firstIndex { $0 < rankIndex("A2") } ?? groupLevels.count
        #expect(firstLower > 0, "the current Rank fills first")
        #expect(groupLevels[..<firstLower].allSatisfy { $0 == rankIndex("A2") })
        #expect(groupLevels[firstLower...].allSatisfy { $0 < rankIndex("A2") }, "then lower Ranks")
        #expect(!levels.isEmpty)
        #expect(rest.allSatisfy { !(bank.group(id: $0.groupId)?.isField ?? true) }, "field packs only when chosen")
    }

    @Test("word-games/15#AC2 (#15) the picker keeps only words the game can use, and skips hidden packs when filling")
    func ac2PickerFieldsAndHidden() {
        let a1 = bank.groups.filter { $0.level == "A1" && !$0.isField }
        var generator = Seeded(state: 5)
        let picker = WordGamePicker(bank: bank, enrollments: [], rank: "A1", hidden: [a1[0].id])
        let words = picker.words(for: .gaps, count: 30, using: &generator)
        #expect(words.allSatisfy { WordGame.gaps.canUse($0) && !$0.parsedExamples.isEmpty })
        #expect(words.allSatisfy { $0.groupId != a1[0].id })
    }

    @Test("word-games/15#AC2 (#15) a chosen pack comes first, then the usual fill")
    func ac2ChosenPack() throws {
        let pack = try #require(bank.groups.first { $0.isField })
        let training = try #require(bank.groups.first { $0.level == "A1" && !$0.isField }?.words.first)
        var generator = Seeded(state: 9)
        let picker = WordGamePicker(bank: bank, enrollments: [enrollment(training)], rank: "A1")
        let words = picker.words(for: .gaps, count: 10, pack: pack.id, using: &generator)
        let usable = pack.words.filter(WordGame.gaps.canUse)
        #expect(words.count == 10)
        #expect(words.prefix(min(10, usable.count)).allSatisfy { $0.groupId == pack.id }, "the chosen pack first")
    }

    @Test("word-games/15#AC2 (#15) a new A1 learner with no training words can start Gaps")
    func ac2NewLearnerCanStart() throws {
        for seed in UInt64(1)...20 {
            let gaps = try game(seed: seed, rank: "A1")
            #expect(gaps.items.count == GapsGame.wordCount)
        }
        var generator = Seeded(state: 1)
        #expect(GapsGame(words: Array(bank.words.prefix(9)), bank: bank, using: &generator) == nil, "a game starts only with its full count")
    }

    // MARK: AC3 Gaps play

    @Test("word-games/15#AC3 (#15) Gaps blanks the word in one of its example sentences and offers four distinct choices")
    func ac3Blanks() throws {
        let gaps = try game()
        for item in gaps.items {
            let word = try #require(bank.word(id: item.wordID))
            let example = try #require(word.parsedExamples.first { $0.blanked == item.sentence })
            #expect(item.answer == example.form)
            #expect(item.sentence.contains("___"))
            #expect(!LexiconPracticeBuilder.mentions(item.sentence.replacingOccurrences(of: "___", with: " "), example.form))
            #expect(item.choices.count == 4)
            #expect(item.choices.contains(item.answer))
            #expect(Set(item.choices.map(LexiconKey.normalize)).count == 4)
            #expect(item.meaning == word.meaning)
        }
    }

    @Test("word-games/15#AC3 (#15) typed, dictated or chosen answers are checked with case and end punctuation ignored")
    func ac3AnswerForms() throws {
        var gaps = try game()
        let first = try #require(gaps.current)
        let answer = first.answer
        #expect(gaps.answer(answer.uppercased() + ".") == .right, "dictation adds capitals and a full stop")
        #expect(gaps.answer("again") == nil, "one answer per word")
        gaps.advance()
        #expect(gaps.answer("  " + (gaps.current?.answer ?? "") + "!  ") == .right)
        gaps.advance()
        let third = try #require(gaps.current)
        let wrongChoice = try #require(third.choices.first { $0 != third.answer })
        #expect(gaps.answer(wrongChoice) == .wrong)
        gaps.advance()
        #expect(gaps.answer(try #require(gaps.current?.answer).capitalized + "?") == .right)
        gaps.advance()
        #expect(gaps.answer("") == nil, "an empty answer is not a move")
        #expect(gaps.answer("zzzz") == .wrong)
        #expect(gaps.score == 3)
    }

    @Test("word-games/15#AC3 (#15) right or wrong is known within 0.3 s of the answer")
    func ac3FeedbackWithinBudget() throws {
        var gaps = try game()
        let clock = ContinuousClock()
        var slowest = Duration.zero
        while let item = gaps.current {
            let start = clock.now
            let outcome = gaps.answer(item.choices.last ?? "")
            slowest = max(slowest, clock.now - start)
            #expect(outcome != nil)
            #expect(gaps.lastOutcome == outcome, "the outcome is shown before the next item")
            gaps.advance()
        }
        #expect(slowest < .milliseconds(300))
    }

    @Test("word-games/15#AC3 (#15) the same seed gives the same game")
    func ac3Seeded() throws {
        #expect(try game(seed: 42) == game(seed: 42))
        #expect(try game(seed: 42) != game(seed: 43))
    }

    // MARK: AC4 results and Add to training

    @Test("word-games/15#AC4 (#15) after 10 words the results list every word with its meaning and mark the misses")
    func ac4Results() throws {
        var gaps = try game()
        var expectedMissed: [String] = []
        for index in 0..<GapsGame.wordCount {
            #expect(!gaps.isFinished)
            let item = try #require(gaps.current)
            if index % 3 == 0 { gaps.answer("nope"); expectedMissed.append(item.wordID) } else { gaps.answer(item.answer) }
            gaps.advance()
        }
        #expect(gaps.isFinished)
        #expect(gaps.current == nil)
        #expect(!gaps.isPerfect)
        #expect(gaps.score == 6)
        let rows = gaps.results
        #expect(rows.map(\.wordID) == gaps.items.map(\.wordID))
        for row in rows {
            let word = try #require(bank.word(id: row.wordID))
            #expect(row.lemma == word.lemma && row.meaning == word.meaning)
        }
        #expect(rows.filter { !$0.correct }.map(\.wordID) == expectedMissed)
    }

    @Test("word-games/15#AC4 (#15) a game with every word right is perfect")
    func ac4Perfect() throws {
        var gaps = try game()
        while let item = gaps.current { gaps.answer(item.answer); gaps.advance() }
        #expect(gaps.isPerfect && gaps.score == GapsGame.wordCount)
    }

    @Test("word-games/15#AC4 (#15) Add to training creates a review card only when the word has none, and never grades one")
    func ac4AddToTraining() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let words = bank.groups.first { $0.level == "A1" && !$0.isField }!.words
        let fresh = words[0], trained = words[1]
        let card = try #require(try repo.startLexiconWords([trained], bankVersion: "1").first)
        _ = try repo.recordVocabularyRecall(card: card, rating: .good, draft: RecallDraft(revealed: true))
        let cardsBefore = try repo.document().reviewCards
        let enrollmentsBefore = try repo.vocabularyEnrollments()

        #expect(try repo.addToTraining(trained, bankVersion: "1") == false, "already in training: nothing changes")
        #expect(try repo.document().reviewCards == cardsBefore)
        #expect(try repo.vocabularyEnrollments() == enrollmentsBefore)

        #expect(try repo.addToTraining(fresh, bankVersion: "1") == true)
        #expect(try repo.addToTraining(fresh, bankVersion: "1") == false, "a second tap adds nothing")
        let after = try repo.vocabularyEnrollments()
        #expect(after.count == enrollmentsBefore.count + 1)
        #expect(after.filter { $0.itemId == fresh.itemId }.count == 1)
        #expect(try repo.document().reviewCards == cardsBefore, "no card is graded")
        #expect(try repo.lexiconStages(bank: bank)[fresh.id] == .new)
        #expect(try repo.isInTraining(fresh) && repo.isInTraining(trained))
    }

    @Test("word-games/15#AC4 (#15) Add to training turns on a word that was saved but not in training, without a new card")
    func ac4AddSavedWord() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let word = bank.groups.first { $0.level == "A1" && !$0.isField }!.words[2]
        let saved = try #require(try repo.startLexiconWords([word], bankVersion: "1").first)
        var document = try repo.document()
        document.vocabularyEnrollments[document.vocabularyEnrollments.firstIndex { $0.id == saved.id }!].inReview = false
        try repo.write(document)
        #expect(try !repo.isInTraining(word))
        #expect(try repo.addToTraining(word, bankVersion: "1"))
        #expect(try repo.isInTraining(word))
        #expect(try repo.vocabularyEnrollments().filter { $0.itemId == word.itemId }.count == 1)
        #expect(try repo.document().reviewCards.isEmpty)
    }

    // MARK: AC5 game log

    @Test("word-games/15#AC5 (#15) finishing Gaps saves one game record through the game log; quitting saves nothing")
    func ac5FinishAndQuit() throws {
        let (repo, root) = try repository()
        defer { try? FileManager.default.removeItem(at: root) }
        let epoch = try repo.learningDataEpoch()
        var gaps = try game()
        gaps.answer(gaps.current!.answer); gaps.advance()
        #expect(try repo.finishGame(gaps, id: UUID(), epoch: epoch) == nil, "a quit game is not saved")
        #expect(try repo.gameLog().records.isEmpty)
        #expect(try repo.rewardLedger().xp == 0)

        while let item = gaps.current { gaps.answer(item.answer); gaps.advance() }
        let id = UUID()
        let record = try #require(try repo.finishGame(gaps, id: id, epoch: epoch))
        #expect(record.game == .gaps)
        #expect(record.score == GapsGame.wordCount)
        #expect(record.perfect)
        #expect(record.wordIDs == gaps.items.map(\.wordID))
        #expect(try repo.finishGame(gaps, id: id, epoch: epoch) == nil, "finish twice saves once")
        #expect(try repo.gameLog().tally(.gaps) == GameTally(finished: 1, perfect: 1))
    }

    // MARK: AC6 practice screen

    @Test("word-games/15#AC6 (#15) Gaps and its results carry the Lexicon practice marker, which hides the tab bar and counts practice time")
    func ac6PracticeMarker() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../SpeechCoachAI/Features/Games/GapsGameView.swift").standardizedFileURL
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains(".practiceScreen(area: .lexicon)"))
        #expect(source.contains("WordGameResultsView("), "results are shown inside the marked game screen")
    }

    // MARK: AC7 docs

    @Test("word-games/15#AC7 (#15) the Lexicon spec describes Games and Gaps")
    func ac7LexiconSpecDescribesGames() throws {
        let doc = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../docs/product-specification/lexicon.md").standardizedFileURL
        let text = try String(contentsOf: doc, encoding: .utf8)
        for phrase in ["## Games", "**Gaps:**", "Word picker", "Add to training", "Show choices", "dictation", "practice time", "leaving early saves nothing"] {
            #expect(text.contains(phrase), "lexicon.md should mention \(phrase)")
        }
    }
}
