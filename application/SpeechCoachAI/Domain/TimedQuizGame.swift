import Foundation

/// Timed Quiz (spec #13): 60 seconds to match meanings to words. Each item shows one meaning and four word choices, one
/// of them right. Up to 30 words. The score is the number of right answers; perfect needs no wrong answer and at least
/// `WordGame.minimumPerfectScore` right. Never grades review cards (ADR-0014).
/// Time up with no answer counts as quit (owner decision 2026-12-15, #33).
/// Every move takes the time since the game started, so the screen passes a live clock and tests pass any time.
struct TimedQuizGame: WordGameRules, Equatable {
    static let game = WordGame.timedQuiz
    static let wordCount = 30
    static let choiceCount = 4
    static let duration: Duration = .seconds(60)
    /// Words to ask the picker for: a few spare, because a repeated spelling or a word without three wrong choices is skipped.
    static let pickCount = wordCount + 10

    enum Outcome: Equatable { case right, wrong }

    struct Item: Equatable, Identifiable {
        var wordID: String
        var lemma: String
        var meaning: String
        /// The right choice: the word itself.
        var answer: String
        /// Four distinct words, the answer among them.
        var choices: [String]
        var id: String { wordID }
    }

    private(set) var items: [Item]
    /// Outcomes of the words answered so far, in order.
    private(set) var outcomes: [Outcome] = []
    /// The word on screen. Moves past an answered word with `advance()`.
    private(set) var position = 0
    /// Set once the clock reaches `duration`.
    private(set) var isTimeUp = false

    /// Builds a game from the picker's words. Nil when fewer than `wordCount` of them have a meaning and choices.
    init?<G: RandomNumberGenerator>(words: [LexiconWord], bank: LexiconBank, using generator: inout G) {
        var built: [Item] = []
        var lemmas = Set<String>()
        for word in words where built.count < Self.wordCount && !word.meaning.isEmpty {
            guard lemmas.insert(LexiconKey.normalize(word.lemma)).inserted else { continue }
            let others = Self.distractors(for: word, bank: bank, using: &generator)
            guard others.count == Self.choiceCount - 1 else { continue }
            built.append(Item(wordID: word.id, lemma: word.lemma, meaning: word.meaning, answer: word.lemma,
                              choices: ([word.lemma] + others).shuffled(using: &generator)))
        }
        guard built.count == Self.wordCount else { return nil }
        items = built
    }

    /// Stays on the last word after its answer, so its outcome can show; nil once time is up.
    var current: Item? { isTimeUp || position >= items.count ? nil : items[position] }
    /// The outcome of the word on screen, once it is answered.
    var lastOutcome: Outcome? { position < outcomes.count ? outcomes[position] : nil }
    var isFinished: Bool { isTimeUp || outcomes.count == items.count }
    var score: Int { outcomes.filter { $0 == .right }.count }
    /// Time up with no answer is a quit: nothing is saved (#33).
    var hasLearnerMove: Bool { !outcomes.isEmpty }
    var isPerfect: Bool { isFinished && !outcomes.contains(.wrong) && score >= Self.game.minimumPerfectScore }

    /// Only the words answered: the one on screen when time ran out was not met.
    var results: [WordGameResultRow] {
        zip(items, outcomes).map { WordGameResultRow(wordID: $0.wordID, lemma: $0.lemma, meaning: $0.meaning, correct: $1 == .right) }
    }

    /// Time left at `elapsed`, never below zero.
    func remaining(at elapsed: Duration) -> Duration { max(.zero, Self.duration - elapsed) }

    /// Whole seconds left at `elapsed`, rounded up, for the countdown.
    func secondsLeft(at elapsed: Duration) -> Int {
        let left = remaining(at: elapsed).components
        return Int(left.seconds) + (left.attoseconds > 0 ? 1 : 0)
    }

    /// Ends the game once `elapsed` reaches the duration.
    mutating func tick(at elapsed: Duration) {
        if elapsed >= Self.duration { isTimeUp = true }
    }

    /// Checks a chosen word for the item on screen. Nil (no move) when time is up or the item is already answered.
    @discardableResult
    mutating func answer(_ choice: String, at elapsed: Duration) -> Outcome? {
        tick(at: elapsed)
        guard let item = current, outcomes.count == position else { return nil }
        let outcome: Outcome = LexiconKey.normalize(choice) == LexiconKey.normalize(item.answer) ? .right : .wrong
        outcomes.append(outcome)
        return outcome
    }

    /// Moves to the next word after the one on screen is answered.
    mutating func advance() {
        guard position < outcomes.count else { return }
        position += 1
    }

    /// Other words of the same part of speech first, then any word. Each a different spelling from the answer, and never a
    /// spelling that some bank word gives this same meaning.
    private static func distractors<G: RandomNumberGenerator>(for word: LexiconWord, bank: LexiconBank,
                                                              using generator: inout G) -> [String] {
        let answer = LexiconKey.normalize(word.lemma)
        let others = bank.words.filter { $0.id != word.id && LexiconKey.normalize($0.lemma) != answer }
        let sameMeaning = Set(bank.words.filter { $0.meaning == word.meaning }.map { LexiconKey.normalize($0.lemma) })
        var seen: Set<String> = [answer]
        var picked: [String] = []
        for tier in [others.filter { $0.pos == word.pos && $0.groupId == word.groupId }, others.filter { $0.pos == word.pos }, others] {
            for candidate in tier.shuffled(using: &generator) {
                let key = LexiconKey.normalize(candidate.lemma)
                guard !sameMeaning.contains(key), seen.insert(key).inserted else { continue }
                picked.append(candidate.lemma)
                if picked.count == choiceCount - 1 { return picked }
            }
        }
        return picked
    }
}
