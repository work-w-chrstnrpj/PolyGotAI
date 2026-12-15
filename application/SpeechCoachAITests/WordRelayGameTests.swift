import Foundation
import Testing
@testable import SpeechCoachAI

/// Ticket #22 (spec #13, ADR-0014): Word Relay rules with a fake word checker and a fixed clock, the Coach's word order,
/// the on-device checker, and saving a finished game. Synthetic data and isolated stores only.
@Suite(.serialized)
struct WordRelayGameTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private struct FakeChecker: WordChecker {
        var words: Set<String> = []
        func isWord(_ word: String) -> Bool { words.contains(word) }
    }

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
    }

    private func word(_ lemma: String, level: String = "A1") -> LexiconWord {
        LexiconWord(lemma: lemma, pos: "noun", meaning: "Meaning of \(lemma).", examples: [], wrong: [], cefr: level,
                    id: "\(level.lowercased()).test.\(lemma)", groupId: "\(level.lowercased()).test")
    }

    private func bank(_ words: [LexiconWord]) -> LexiconBank {
        LexiconBank(groups: [LexiconGroup(id: "a1.test", title: "Test", level: "A1", tagline: "", sources: [], words: words)])
    }

    /// A game whose Coach knows only `coach` (in that order), with the same words as the whole bank.
    private func game(_ coach: [String], alsoInBank: [String] = []) throws -> WordRelayGame {
        let words = coach.map { word($0) }
        return try #require(WordRelayGame(coachWords: words, bank: bank(words + alsoInBank.map { word($0) }), startedAt: start))
    }

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    // MARK: AC1 learner's word

    @Test("word-games/22#AC1 (#22) a word with the needed first letter that the checker knows extends the chain, then the Coach replies")
    func ac1ValidWord() throws {
        var relay = try game(["apple", "goat"])
        #expect(relay.chain.map(\.word) == ["apple"], "the Coach opens")
        #expect(relay.neededLetter == "e")
        let move1 = relay.play("Egg.", at: at(3), checker: FakeChecker(words: ["egg"]))
        #expect(move1 == .accepted, "case and end punctuation ignored")
        #expect(relay.turn == .coach)
        relay.coachPlays(at: at(4))
        #expect(relay.chain.map(\.word) == ["apple", "egg", "goat"])
        #expect(relay.chain.map(\.player) == [.coach, .learner, .coach])
        #expect(relay.turn == .learner && !relay.isFinished)
    }

    @Test("word-games/22#AC1 (#22) a word with the wrong first letter ends the game with a one-line reason")
    func ac1WrongLetter() throws {
        var relay = try game(["apple"])
        let move2 = relay.play("dog", at: at(2), checker: FakeChecker(words: ["dog"]))
        #expect(move2 == .ended(.wrongLetter(word: "dog", needed: "e")))
        #expect(relay.isFinished && !relay.learnerWon)
        #expect(relay.ending?.reason == "“dog” doesn't start with E.")
        #expect(relay.score == 1)
    }

    @Test("word-games/22#AC1 (#22) repeating a chain word ends the game")
    func ac1Repeat() throws {
        var relay = try game(["tent"])
        let move3 = relay.play("Tent", at: at(1), checker: FakeChecker(words: ["tent"]))
        #expect(move3 == .ended(.repeated("tent")))
        #expect(relay.ending?.reason == "“tent” is already in the chain.")
    }

    @Test("word-games/22#AC1 (#22) a word the checker rejects ends the game; the first letter is checked before the checker")
    func ac1NotAWord() throws {
        var relay = try game(["apple"])
        let move4 = relay.play("eqzz", at: at(1), checker: FakeChecker())
        #expect(move4 == .ended(.notAWord("eqzz")))
        #expect(relay.ending?.reason == "“eqzz” isn't in the dictionary.")
        var order = try game(["apple"])
        let move5 = order.play("qzz", at: at(1), checker: FakeChecker())
        #expect(move5 == .ended(.wrongLetter(word: "qzz", needed: "e")))
        var twoWords = try game(["apple"])
        let move6 = twoWords.play("egg roll", at: at(1), checker: FakeChecker(words: ["egg roll"]))
        #expect(move6 == .ended(.notAWord("egg roll")))
        for ending in [WordRelayGame.Ending.wrongLetter(word: "x", needed: "e"), .repeated("x"), .notAWord("x"), .timeUp, .coachHasNoWord("q")] {
            #expect(!ending.reason.contains("\n") && ending.reason.count <= 60, "one line")
        }
    }

    @Test("word-games/22#AC1 (#22) word-bank words are always valid, even when the checker says no; blank input is no move")
    func ac1BankWordsAlwaysValid() throws {
        var relay = try game(["apple"], alsoInBank: ["egg"])
        let move7 = relay.play("   ", at: at(1), checker: FakeChecker())
        #expect(move7 == nil)
        let move8 = relay.play("egg", at: at(2), checker: FakeChecker())
        #expect(move8 == .accepted)
        #expect(relay.chain.last?.wordID == "a1.test.egg")
    }

    // MARK: AC2 turn clock

    @Test("word-games/22#AC2 (#22) a turn with no word after 15 seconds ends the game")
    func ac2Timeout() throws {
        var relay = try game(["apple"])
        #expect(relay.remaining(at: at(5)) == 10)
        let move9 = relay.expire(at: at(14.9))
        #expect(!move9)
        let move10 = relay.expire(at: at(15))
        #expect(move10)
        #expect(relay.ending == .timeUp && relay.ending?.reason == "Time ran out.")
        var late = try game(["apple"])
        let move11 = late.play("egg", at: at(16), checker: FakeChecker(words: ["egg"]))
        #expect(move11 == .ended(.timeUp), "a word after time is up is too late")
    }

    @Test("word-games/22#AC2 (#22) the clock does not run on the Coach's turn and restarts when the Coach plays")
    func ac2ClockStopsForCoach() throws {
        var relay = try game(["apple", "goat"])
        let move12 = relay.play("egg", at: at(10), checker: FakeChecker(words: ["egg"]))
        #expect(move12 == .accepted)
        #expect(relay.remaining(at: at(100)) == WordRelayGame.turnLength, "the Coach's turn is off the clock")
        let move13 = relay.expire(at: at(100))
        #expect(!move13)
        relay.coachPlays(at: at(100))
        let move14 = relay.expire(at: at(114))
        #expect(!move14)
        #expect(relay.remaining(at: at(110)) == 5)
        let move15 = relay.expire(at: at(115))
        #expect(move15)
    }

    // MARK: AC3 the Coach

    @Test("word-games/22#AC3 (#22) the Coach plays its first unused word for the needed letter")
    func ac3CoachPlaysUnusedWord() throws {
        var relay = try game(["tent", "tart", "toast"])
        let move16 = relay.play("tart", at: at(1), checker: FakeChecker())
        #expect(move16 == .accepted)
        relay.coachPlays(at: at(2))
        #expect(relay.chain.map(\.word) == ["tent", "tart", "toast"])
        #expect(relay.chain.last?.player == .coach && relay.chain.last?.wordID == "a1.test.toast")
    }

    @Test("word-games/22#AC3 (#22) when the Coach has no word for the letter, the game ends and the learner wins")
    func ac3CoachHasNoWord() throws {
        var relay = try game(["tent", "trap"])
        let move17 = relay.play("trap", at: at(1), checker: FakeChecker())
        #expect(move17 == .accepted)
        relay.coachPlays(at: at(2))
        #expect(relay.ending == .coachHasNoWord("p"))
        #expect(relay.isFinished && relay.learnerWon)
        #expect(relay.ending?.reason == "The Coach has no word for P. You win!")
        #expect(relay.score == 2)
    }

    @Test("word-games/22#AC3 (#22) the Coach's words: the learner's Rank first, then lower Ranks, then higher; only usable words")
    func ac3CoachPrefersRank() {
        let bundled = LexiconBankLoader.bundled
        var generator = Seeded(state: 7)
        let picker = WordGamePicker(bank: bundled, enrollments: [], rank: "B1")
        let words = WordRelayGame.coachWords(picker: picker, using: &generator)
        let levels = words.map { LevelGate.levels.firstIndex(of: bundled.group(id: $0.groupId)?.level ?? "") ?? -1 }
        let b1 = LevelGate.levels.firstIndex(of: "B1")!
        #expect(!words.isEmpty && levels.first == b1, "the learner's Rank first")
        let firstOther = levels.firstIndex { $0 != b1 } ?? levels.count
        #expect(levels[firstOther...].allSatisfy { $0 != b1 })
        let firstHigher = levels.firstIndex { $0 > b1 } ?? levels.count
        #expect(levels[..<firstHigher].allSatisfy { $0 <= b1 } && levels[firstHigher...].allSatisfy { $0 > b1 }, "higher Ranks last")
        #expect(firstHigher < levels.count, "higher Ranks are a fallback")
        #expect(Set(words.map(\.id)).count == words.count)
        #expect(words.allSatisfy { WordGame.wordRelay.canUse($0) && $0.lemma.allSatisfy(\.isLetter) })
        #expect(words.allSatisfy { !(bundled.group(id: $0.groupId)?.isField ?? true) }, "field packs only when chosen")
    }

    // MARK: AC4 score and perfect

    /// Coach and learner words that all start and end with "t", so a chain of any length can be built.
    private func longGame(learnerTurns: Int) throws -> WordRelayGame {
        let letters = "abcdefghijklmnopqrs"
        let coach = letters.map { "tc\($0)t" }
        let learner = letters.map { "tl\($0)t" }
        var relay = try game(coach)
        var clock: TimeInterval = 0
        for index in 0..<learnerTurns {
            clock += 5
            let move = relay.play(learner[index], at: at(clock), checker: FakeChecker(words: Set(learner)))
            #expect(move == .accepted)
            clock += 1
            relay.coachPlays(at: at(clock))
        }
        clock += 15
        relay.expire(at: at(clock))
        return relay
    }

    @Test("word-games/22#AC4 (#22) the score is the chain length; 20 words before the learner misses a turn is a perfect game")
    func ac4ScoreAndPerfect() throws {
        let short = try longGame(learnerTurns: 9) // 1 + 9 × 2 = 19 words, then a miss
        #expect(short.isFinished && short.score == 19 && short.chain.count == 19)
        #expect(!short.isPerfect, "19 is one short")
        let perfect = try longGame(learnerTurns: 10) // 21 words
        #expect(perfect.score == 21 && perfect.isPerfect)
        #expect(WordRelayGame.perfectLength == 20)
        var won = try game(["tent", "trap"])
        won.play("trap", at: at(1), checker: FakeChecker())
        won.coachPlays(at: at(2))
        #expect(won.learnerWon && !won.isPerfect, "a short win is not perfect")
    }

    @Test("word-games/22#AC4 (#22) results list the chain's bank words with meanings, in play order")
    func ac4Results() throws {
        var relay = try game(["apple", "goat"], alsoInBank: ["egg"])
        relay.play("egg", at: at(1), checker: FakeChecker())
        relay.coachPlays(at: at(2))
        relay.play("tiger", at: at(3), checker: FakeChecker(words: ["tiger"]))
        relay.coachPlays(at: at(4))
        #expect(relay.results.map(\.lemma) == ["apple", "egg", "goat"], "tiger is not a bank word")
        #expect(relay.results.allSatisfy { $0.meaning.hasPrefix("Meaning of") })
        #expect(relay.wordIDs == ["a1.test.apple", "a1.test.egg", "a1.test.goat"])
    }

    // MARK: AC5 checker

    @Test("word-games/22#AC5 (#22) the app checks words with the on-device spell checker, offline")
    func ac5SpellChecker() {
        let checker = SpellCheckWordChecker()
        for word in ["house", "elephant", "running", "quickly"] { #expect(checker.isWord(word), "\(word)") }
        for word in ["xqzvbn", "elefantt", "", "two words", "abc1"] { #expect(!checker.isWord(word), "\(word)") }
    }

    @Test("word-games/33#AC1 (#33) a one-letter word other than a or I is not a word")
    func issue33ac1SingleLetters() throws {
        let checker = SpellCheckWordChecker()
        for word in ["a", "A", "i", "I"] { #expect(checker.isWord(word), "\(word)") }
        for word in ["t", "T", "e", "x", "s", "o"] { #expect(!checker.isWord(word), "\(word)") }
        var relay = try game(["apple"])
        #expect(relay.play("e", at: at(1), checker: checker) == .ended(.notAWord("e")))
    }

    // MARK: #33 review fixes

    @Test("word-games/33#AC2 (#33) results and the saved word ids list every word played, even a second bank word with the same lemma")
    func issue33ac2DuplicateLemma() throws {
        let apple = word("apple"), egg = word("egg"), goat1 = word("goat"), goat2 = word("goat", level: "A2")
        let twoPacks = LexiconBank(groups: [
            LexiconGroup(id: "a1.test", title: "Test", level: "A1", tagline: "", sources: [], words: [apple, egg, goat1]),
            LexiconGroup(id: "a2.test", title: "Test 2", level: "A2", tagline: "", sources: [], words: [goat2]),
        ])
        var relay = try #require(WordRelayGame(coachWords: [apple, goat2], bank: twoPacks, startedAt: start))
        relay.play("egg", at: at(1), checker: FakeChecker())
        relay.coachPlays(at: at(2))
        #expect(relay.chain.last?.wordID == "a2.test.goat", "the Coach plays the second copy")
        relay.expire(at: at(30))
        #expect(relay.results.map(\.wordID) == ["a1.test.apple", "a1.test.egg", "a2.test.goat"])
        #expect(relay.wordIDs == ["a1.test.apple", "a1.test.egg", "a2.test.goat"])
    }

    @Test("word-games/33#AC4 (#33) a timeout before the learner adds a word is a quit: nothing is saved")
    func issue33ac4IdleTimeoutIsQuit() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RELAY-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LearnerRepository(root: root, now: { start }, uptime: { 0 }, protectedDataAvailable: { true })
        let epoch = try repo.learningDataEpoch()
        var idle = try game(["apple"])
        let expired = idle.expire(at: at(15))
        #expect(expired)
        #expect(idle.isFinished && !idle.hasLearnerMove)
        #expect(try repo.finishGame(idle, id: UUID(), epoch: epoch) == nil, "an idle game is not saved")
        var late = try game(["apple"])
        late.play("egg", at: at(16), checker: FakeChecker(words: ["egg"]))
        #expect(late.isFinished && !late.hasLearnerMove, "a word after time is up is no move")
        #expect(try repo.gameLog().records.isEmpty)

        var wrong = try game(["apple"])
        wrong.play("dog", at: at(2), checker: FakeChecker(words: ["dog"]))
        #expect(wrong.isFinished && wrong.hasLearnerMove, "a word that ends the game is a move")
        let oneWord = try longGame(learnerTurns: 1)
        #expect(oneWord.isFinished && oneWord.hasLearnerMove)
        #expect(try repo.finishGame(oneWord, id: UUID(), epoch: epoch) != nil)
        #expect(try repo.gameLog().tally(.wordRelay) == GameTally(finished: 1, perfect: 0))
    }

    // MARK: AC6 saved and listed

    @Test("word-games/22#AC6 (#22) Word Relay is in the games list after Gaps")
    func ac6Listed() throws {
        let gaps = try #require(WordGame.listed.firstIndex(of: .gaps))
        let relay = try #require(WordGame.listed.firstIndex(of: .wordRelay))
        #expect(gaps < relay)
    }

    @Test("word-games/22#AC6 (#22) finishing saves one game record with the chain length; quitting saves nothing")
    func ac6FinishSaves() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RELAY-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LearnerRepository(root: root, now: { start }, uptime: { 0 }, protectedDataAvailable: { true })
        let epoch = try repo.learningDataEpoch()
        let quit = try game(["apple"])
        #expect(try repo.finishGame(quit, id: UUID(), epoch: epoch) == nil, "a quit game is not saved")
        let perfect = try longGame(learnerTurns: 10)
        let record = try #require(try repo.finishGame(perfect, id: UUID(), epoch: epoch))
        #expect(record.game == .wordRelay && record.score == 21 && record.perfect)
        #expect(try repo.gameLog().tally(.wordRelay) == GameTally(finished: 1, perfect: 1))
    }
}
