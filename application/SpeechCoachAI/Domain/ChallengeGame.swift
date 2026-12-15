import Foundation

/// Challenge (spec #13): ten questions of four kinds (meaning, synonym, antonym, fill the gap), one word each, with three
/// lives. A wrong answer costs a life; at 0 lives the game ends and counts as finished. Never grades review cards (ADR-0014).
struct ChallengeGame: WordGameRules, Equatable {
    static let game = WordGame.challenge
    static let questionCount = 10
    static let lives = 3
    /// How many words to ask the picker for, so every kind can find a word with its field.
    static let poolSize = 40

    enum Outcome: Equatable { case right, wrong }

    enum Kind: String, CaseIterable, Equatable {
        case meaning, synonym, antonym, gap

        /// Whether the word has the field this kind needs. The meaning kind also needs a meaning that does not name the word.
        func canAsk(_ word: LexiconWord) -> Bool {
            switch self {
            case .meaning: !LexiconPracticeBuilder.mentions(word.meaning, word.lemma)
            case .synonym: !word.synonyms.isEmpty
            case .antonym: !word.antonyms.isEmpty
            case .gap: !word.parsedExamples.isEmpty
            }
        }

        /// The short label above the question.
        var title: String {
            switch self {
            case .meaning: "Meaning"
            case .synonym: "Synonym"
            case .antonym: "Opposite"
            case .gap: "Fill the gap"
            }
        }
    }

    struct Item: Equatable, Identifiable {
        var wordID: String
        var lemma: String
        var meaning: String
        var kind: Kind
        var prompt: String
        var answer: String
        /// Four distinct choices, the answer among them.
        var choices: [String]
        var id: String { wordID }
    }

    private(set) var items: [Item]
    /// Outcomes of the questions answered so far, in order.
    private(set) var outcomes: [Outcome] = []
    /// The question on screen. Moves past an answered question with `advance()` while lives are left.
    private(set) var position = 0

    /// Builds a game from the picker's words: one word for each kind first (rarest field first), then the rest in any kind
    /// the word supports, then shuffled. Nil when the words cannot give ten questions covering all four kinds.
    init?<G: RandomNumberGenerator>(words: [LexiconWord], bank: LexiconBank, using generator: inout G) {
        var built: [Item] = []
        var used = Set<String>()
        for kind in [Kind.antonym, .synonym, .gap, .meaning] {
            var found: Item?
            for word in words where found == nil && !used.contains(word.id) && kind.canAsk(word) {
                found = Self.question(kind, word, bank: bank, using: &generator)
            }
            guard let found else { return nil }
            built.append(found); used.insert(found.wordID)
        }
        for word in words where built.count < Self.questionCount && !used.contains(word.id) {
            for kind in Kind.allCases.shuffled(using: &generator) where kind.canAsk(word) {
                if let item = Self.question(kind, word, bank: bank, using: &generator) {
                    built.append(item); used.insert(word.id); break
                }
            }
        }
        guard built.count == Self.questionCount else { return nil }
        items = built.shuffled(using: &generator)
    }

    var current: Item? { position < items.count ? items[position] : nil }
    /// The outcome of the question on screen, once it is answered.
    var lastOutcome: Outcome? { position < outcomes.count ? outcomes[position] : nil }
    var wrongCount: Int { outcomes.filter { $0 == .wrong }.count }
    var livesLeft: Int { max(0, Self.lives - wrongCount) }
    var isOutOfLives: Bool { livesLeft == 0 }
    var isFinished: Bool { isOutOfLives || outcomes.count == items.count }
    var score: Int { outcomes.filter { $0 == .right }.count }
    var isPerfect: Bool { isFinished && wrongCount == 0 }

    /// The questions answered, in play order. Fewer than ten when the lives ran out.
    var results: [WordGameResultRow] {
        zip(items, outcomes).map { WordGameResultRow(wordID: $0.wordID, lemma: $0.lemma, meaning: $0.meaning, correct: $1 == .right) }
    }

    /// Checks a chosen answer for the question on screen. Nil (no move) when it is already answered or the game is over.
    @discardableResult
    mutating func answer(_ choice: String) -> Outcome? {
        guard !isFinished, let item = current, outcomes.count == position else { return nil }
        let outcome: Outcome = LexiconKey.normalize(choice) == LexiconKey.normalize(item.answer) ? .right : .wrong
        outcomes.append(outcome)
        return outcome
    }

    /// Moves to the next question after the one on screen is answered. Does nothing once the game is finished.
    mutating func advance() {
        guard !isFinished, position < outcomes.count else { return }
        position += 1
    }

    /// One question of `kind` for `word`, built with the Vocabulary Enricher's question makers.
    private static func question<G: RandomNumberGenerator>(_ kind: Kind, _ word: LexiconWord, bank: LexiconBank,
                                                           using generator: inout G) -> Item? {
        let made: LexiconQuestion? = switch kind {
        case .meaning: LexiconPracticeBuilder.meaningQuestion(word, bank: bank, using: &generator)
        case .synonym: LexiconPracticeBuilder.synonymQuestion(word, bank: bank, using: &generator)
        case .antonym: LexiconPracticeBuilder.antonymQuestion(word, bank: bank, using: &generator)
        case .gap: LexiconPracticeBuilder.sentenceQuestion(word, bank: bank, using: &generator)
        }
        guard let made, let answer = made.activity.answer, let prompt = made.activity.prompt,
              let choices = made.activity.exercise?.options, choices.count == 4 else { return nil }
        return Item(wordID: word.id, lemma: word.lemma, meaning: word.meaning, kind: kind, prompt: prompt, answer: answer, choices: choices)
    }
}
