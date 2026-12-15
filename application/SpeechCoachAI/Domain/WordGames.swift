import Foundation

// MARK: Word games: catalog, rules shape and word picker (spec #13, ADR-0014)

extension WordGame {
    var title: String {
        switch self {
        case .timedQuiz: "Timed Quiz"
        case .challenge: "Challenge"
        case .hangman: "Hangman"
        case .gaps: "Gaps"
        case .wordRelay: "Word Relay"
        case .wordSearch: "Word Search"
        case .crossword: "Crossword"
        }
    }

    var symbol: String {
        switch self {
        case .timedQuiz: "timer"
        case .challenge: "heart.circle"
        case .hangman: "balloon"
        case .gaps: "text.badge.plus"
        case .wordRelay: "arrow.triangle.2.circlepath"
        case .wordSearch: "square.grid.3x3"
        case .crossword: "squareshape.split.3x3"
        }
    }

    /// One short line under the game's name.
    var tagline: String {
        switch self {
        case .timedQuiz: "Beat the clock"
        case .challenge: "Three lives, ten words"
        case .hangman: "Guess the word by letters"
        case .gaps: "Fill the word into a sentence"
        case .wordRelay: "Chain words with the Coach"
        case .wordSearch: "Find the hidden words"
        case .crossword: "Fill the grid from clues"
        }
    }

    /// Whether a word has the fields this game uses.
    func canUse(_ word: LexiconWord) -> Bool {
        switch self {
        case .timedQuiz: !word.meaning.isEmpty
        case .challenge: ChallengeGame.Kind.allCases.contains { $0.canAsk(word) }
        case .hangman: HangmanGame.canUse(word)
        case .gaps: !word.parsedExamples.isEmpty
        case .wordRelay: word.lemma.count >= 2 && word.lemma.allSatisfy { $0.isASCII && $0.isLetter }
        case .wordSearch: WordSearchGrid.gridText(word.lemma).map { WordSearchGame.wordLengths.contains($0.count) } == true
            && !word.meaning.isEmpty && !LexiconPracticeBuilder.mentions(word.meaning, word.lemma)
        case .crossword: CrosswordGame.canUse(word)
        }
    }
}

/// One line of a results screen: a word met in the game, its meaning, and whether the learner got it.
struct WordGameResultRow: Equatable, Identifiable {
    var wordID: String
    var lemma: String
    var meaning: String
    var correct: Bool
    var id: String { wordID }
}

/// The shape every word game's rules share: a pure value driven by moves. No UI or persistence.
/// `LearnerRepository.finishGame(_:id:epoch:)` saves any finished game through the game log.
protocol WordGameRules {
    static var game: WordGame { get }
    var isFinished: Bool { get }
    var score: Int { get }
    var isPerfect: Bool { get }
    /// Every word met, in play order.
    var results: [WordGameResultRow] { get }
    /// Whether the learner made any move. A finished game with no learner move counts as quit: nothing is saved
    /// (owner decision 2026-12-15, #33). Games that only finish on a learner move keep the default `true`.
    var hasLearnerMove: Bool { get }
}

extension WordGameRules {
    var hasLearnerMove: Bool { true }
    var wordIDs: [String] { results.map(\.wordID) }
    var missed: [WordGameResultRow] { results.filter { !$0.correct } }
}

/// Picks the words for a game: the learner's training words first, then words from packs at the current Rank, then lower
/// Ranks (nearest first). A chosen pack comes before all of these. Only words the game can use, each once. Field packs are
/// used only when chosen; hidden packs are skipped when filling.
struct WordGamePicker {
    var bank: LexiconBank
    var enrollments: [VocabularyEnrollment]
    /// The learner's current Rank (highest unlocked CEFR level).
    var rank: String
    var hidden: Set<String> = []

    /// Bank words in training, in the order they were enrolled.
    var trainingWords: [LexiconWord] {
        let byItem = Dictionary(bank.words.map { ($0.itemId, $0) }, uniquingKeysWith: { first, _ in first })
        return enrollments.filter { $0.inReview && $0.senseId == LexiconWord.senseId }
            .sorted { $0.enrolledAt < $1.enrolledAt }
            .compactMap { byItem[$0.itemId] }
    }

    /// Up to `count` words. Fewer only when the whole bank at or below the Rank cannot fill the game.
    func words<G: RandomNumberGenerator>(for game: WordGame, count: Int, pack: String? = nil, using generator: inout G) -> [LexiconWord] {
        let ceiling = LevelGate.levels.firstIndex(of: rank.uppercased()) ?? 0
        var tiers: [[LexiconWord]] = []
        if let pack, let group = bank.group(id: pack) { tiers.append(group.words) }
        tiers.append(trainingWords)
        for level in LevelGate.levels.prefix(ceiling + 1).reversed() {
            tiers.append(bank.groups.filter { !$0.isField && $0.level == level && !hidden.contains($0.id) }.flatMap(\.words))
        }
        var seen = Set<String>()
        var picked: [LexiconWord] = []
        for tier in tiers {
            for word in tier.shuffled(using: &generator) where game.canUse(word) && seen.insert(word.id).inserted {
                picked.append(word)
                if picked.count == count { return picked }
            }
        }
        return picked
    }
}
