import Foundation

/// Gaps (spec #13): ten example sentences, each with the word blanked. The learner types, dictates or chooses the word.
/// Case and end punctuation are ignored. One answer per word, then the next word. Never grades review cards (ADR-0014).
struct GapsGame: WordGameRules, Equatable {
    static let game = WordGame.gaps
    static let wordCount = 10
    static let choiceCount = 4

    enum Outcome: Equatable { case right, wrong }

    struct Item: Equatable, Identifiable {
        var wordID: String
        var lemma: String
        var meaning: String
        /// The example sentence with "___" where the word was.
        var sentence: String
        /// The word form that fills the blank.
        var answer: String
        /// Four distinct choices, the answer among them.
        var choices: [String]
        var id: String { wordID }
    }

    private(set) var items: [Item]
    /// Outcomes of the words answered so far, in order.
    private(set) var outcomes: [Outcome] = []
    /// The word on screen. Moves past an answered word with `advance()`.
    private(set) var position = 0

    /// Builds a game from the picker's words. Nil when fewer than `wordCount` of them have an example and choices.
    init?<G: RandomNumberGenerator>(words: [LexiconWord], bank: LexiconBank, using generator: inout G) {
        var built: [Item] = []
        for word in words where built.count < Self.wordCount {
            guard let example = word.parsedExamples.shuffled(using: &generator).first else { continue }
            let others = Self.distractors(for: word, form: example.form, bank: bank, using: &generator)
            guard others.count == Self.choiceCount - 1 else { continue }
            built.append(Item(wordID: word.id, lemma: word.lemma, meaning: word.meaning, sentence: example.blanked,
                              answer: example.form, choices: ([example.form] + others).shuffled(using: &generator)))
        }
        guard built.count == Self.wordCount else { return nil }
        items = built
    }

    var current: Item? { position < items.count ? items[position] : nil }
    /// The outcome of the word on screen, once it is answered.
    var lastOutcome: Outcome? { position < outcomes.count ? outcomes[position] : nil }
    var isFinished: Bool { outcomes.count == items.count }
    var score: Int { outcomes.filter { $0 == .right }.count }
    var isPerfect: Bool { isFinished && !outcomes.contains(.wrong) }

    var results: [WordGameResultRow] {
        zip(items, outcomes).map { WordGameResultRow(wordID: $0.wordID, lemma: $0.lemma, meaning: $0.meaning, correct: $1 == .right) }
    }

    /// Checks a typed, dictated or chosen answer for the word on screen. Nil (no move) when it is already answered or blank.
    @discardableResult
    mutating func answer(_ text: String) -> Outcome? {
        guard let item = current, outcomes.count == position, !AnswerChecker.words(in: text).isEmpty else { return nil }
        let outcome: Outcome = AnswerChecker.check(text, accepted: [item.answer], allowAlmost: false) == .correct ? .right : .wrong
        outcomes.append(outcome)
        return outcome
    }

    /// Moves to the next word after the one on screen is answered.
    mutating func advance() {
        guard position < outcomes.count else { return }
        position += 1
    }

    /// Other words' forms of the same part of speech first, then any word, each a different spelling from the answer.
    private static func distractors<G: RandomNumberGenerator>(for word: LexiconWord, form: String, bank: LexiconBank,
                                                              using generator: inout G) -> [String] {
        let others = bank.words.filter { $0.id != word.id }
        var seen: Set<String> = [LexiconKey.normalize(form)]
        var picked: [String] = []
        for tier in [others.filter { $0.pos == word.pos && $0.groupId == word.groupId }, others.filter { $0.pos == word.pos }, others] {
            for candidate in tier.shuffled(using: &generator) {
                guard let value = candidate.parsedExamples.first?.form, seen.insert(LexiconKey.normalize(value)).inserted else { continue }
                picked.append(value)
                if picked.count == choiceCount - 1 { return picked }
            }
        }
        return picked
    }
}
