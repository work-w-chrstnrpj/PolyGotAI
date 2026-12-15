import Foundation

/// Says whether a word is a real English word. The app uses the on-device spell checker (`SpellCheckWordChecker`);
/// tests use a fake. Word-bank words never reach it: they are always valid.
protocol WordChecker {
    func isWord(_ word: String) -> Bool
}

/// Word Relay (spec #13): the learner and the Coach take turns building a Word Relay chain. Each word starts with the last
/// letter of the one before; no word twice. The learner has 15 seconds a turn; the clock does not run on the Coach's turn.
/// The Coach opens with the first word. A wrong first letter, a repeat, a word the checker rejects or running out of time
/// ends the game; so does the Coach having no word left (the learner wins). Score: the chain length. Never grades review
/// cards (ADR-0014). Running out of time before the learner adds a word counts as quit (owner decision 2026-12-15, #33).
/// Time comes in with every move, so tests drive it with a fixed clock.
struct WordRelayGame: WordGameRules, Equatable {
    static let game = WordGame.wordRelay
    static let turnLength: TimeInterval = 15
    /// A chain this long when the game ends is a perfect game (glossary "perfect game").
    static let perfectLength = WordGame.wordRelay.minimumPerfectScore

    enum Player: Equatable { case learner, coach }
    enum Move: Equatable { case accepted, ended(Ending) }

    /// One word in the chain. `wordID` is the word-bank id when the word is in the bank.
    struct Link: Equatable {
        var word: String
        var player: Player
        var wordID: String?
    }

    enum Ending: Equatable {
        case wrongLetter(word: String, needed: Character)
        case repeated(String)
        case notAWord(String)
        case timeUp
        case coachHasNoWord(Character)

        /// One line saying why the game ended.
        var reason: String {
            switch self {
            case .wrongLetter(let word, let needed): "“\(word)” doesn't start with \(needed.uppercased())."
            case .repeated(let word): "“\(word)” is already in the chain."
            case .notAWord(let word): "“\(word)” isn't in the dictionary."
            case .timeUp: "Time ran out."
            case .coachHasNoWord(let letter): "The Coach has no word for \(letter.uppercased()). You win!"
            }
        }
    }

    private(set) var chain: [Link] = []
    private(set) var ending: Ending?
    private(set) var turn: Player = .coach
    /// When the learner's turn began. Nil on the Coach's turn, so the clock does not run then.
    private(set) var turnStarted: Date?
    /// The Coach's words, most preferred first.
    private let coachWords: [LexiconWord]
    /// Every word-bank word by its lemma: these are always valid.
    private let bankWords: [String: LexiconWord]
    /// Every word-bank and Coach word by id, for the results. Lemmas repeat across packs, ids don't (#33).
    private let wordsByID: [String: LexiconWord]

    /// Starts a game: the Coach plays its first word and the learner's clock starts at `now`. Nil when the Coach has no word.
    init?(coachWords: [LexiconWord], bank: LexiconBank, startedAt now: Date) {
        self.coachWords = coachWords.filter(WordGame.wordRelay.canUse)
        bankWords = Dictionary(bank.words.filter(WordGame.wordRelay.canUse).map { (Self.key($0.lemma), $0) },
                               uniquingKeysWith: { first, _ in first })
        wordsByID = Dictionary((bank.words + self.coachWords).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard let first = self.coachWords.first else { return nil }
        chain = [Link(word: Self.key(first.lemma), player: .coach, wordID: first.id)]
        turn = .learner
        turnStarted = now
    }

    /// The letter the next word must start with.
    var neededLetter: Character? { chain.last?.word.last(where: \.isLetter) }
    var isFinished: Bool { ending != nil }
    var learnerWon: Bool { if case .coachHasNoWord = ending { true } else { false } }
    var score: Int { chain.count }
    var isPerfect: Bool { isFinished && score >= Self.perfectLength }
    /// The learner added a word, or played one that ended the game. A timeout with neither is a quit (#33).
    var hasLearnerMove: Bool {
        chain.contains { $0.player == .learner } || (ending != nil && ending != .timeUp)
    }

    /// Bank words in the chain, in play order, found by id. Words outside the bank have no meaning to show, so they are
    /// not listed.
    var results: [WordGameResultRow] {
        chain.compactMap { link in
            guard let id = link.wordID, let word = wordsByID[id] else { return nil }
            return WordGameResultRow(wordID: id, lemma: word.lemma, meaning: word.meaning, correct: true)
        }
    }

    /// Seconds left in the learner's turn. A full turn while the Coach plays; zero once the game is over.
    func remaining(at now: Date) -> TimeInterval {
        guard ending == nil else { return 0 }
        guard turn == .learner, let turnStarted else { return Self.turnLength }
        return max(0, Self.turnLength - now.timeIntervalSince(turnStarted))
    }

    /// Ends the game when the learner's turn has run out. Returns whether it did.
    @discardableResult
    mutating func expire(at now: Date) -> Bool {
        guard ending == nil, turn == .learner, remaining(at: now) <= 0 else { return false }
        ending = .timeUp
        return true
    }

    /// The learner plays a typed or dictated word. Nil (no move) when it is blank or not the learner's turn.
    /// Checks in order: time, first letter, repeat, then the word bank and the checker.
    @discardableResult
    mutating func play(_ text: String, at now: Date, checker: some WordChecker) -> Move? {
        guard ending == nil, turn == .learner, let needed = neededLetter else { return nil }
        if expire(at: now) { return .ended(.timeUp) }
        let word = Self.key(text)
        guard !word.isEmpty else { return nil }
        if word.first != needed {
            ending = .wrongLetter(word: word, needed: needed)
        } else if chain.contains(where: { $0.word == word }) {
            ending = .repeated(word)
        } else if let bankWord = bankWords[word] {
            accept(word, wordID: bankWord.id)
        } else if word.allSatisfy({ $0.isLetter || $0 == "'" }) && checker.isWord(word) {
            accept(word, wordID: nil)
        } else {
            ending = .notAWord(word)
        }
        return ending.map(Move.ended) ?? .accepted
    }

    /// The Coach plays its most preferred unused word for the needed letter, and the learner's clock starts at `now`.
    /// With no such word the game ends and the learner wins.
    mutating func coachPlays(at now: Date) {
        guard ending == nil, turn == .coach, let needed = neededLetter else { return }
        let used = Set(chain.map(\.word))
        guard let word = coachWords.first(where: { Self.key($0.lemma).first == needed && !used.contains(Self.key($0.lemma)) }) else {
            ending = .coachHasNoWord(needed)
            return
        }
        chain.append(Link(word: Self.key(word.lemma), player: .coach, wordID: word.id))
        turn = .learner
        turnStarted = now
    }

    private mutating func accept(_ word: String, wordID: String?) {
        chain.append(Link(word: word, player: .learner, wordID: wordID))
        turn = .coach
        turnStarted = nil
    }

    /// Lower case, curly apostrophes made straight, spaces and end punctuation (from dictation) trimmed.
    static func key(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.chain == rhs.chain && lhs.ending == rhs.ending && lhs.turn == rhs.turn && lhs.turnStarted == rhs.turnStarted
            && lhs.coachWords == rhs.coachWords
    }
}

extension WordRelayGame {
    /// The Coach's words, most preferred first: the picker's order (a chosen pack, training words, the learner's Rank, then
    /// lower Ranks), then words above the Rank, nearest first. Only words Word Relay can use.
    static func coachWords<G: RandomNumberGenerator>(picker: WordGamePicker, pack: String? = nil, using generator: inout G) -> [LexiconWord] {
        var words = picker.words(for: .wordRelay, count: picker.bank.words.count, pack: pack, using: &generator)
        var seen = Set(words.map(\.id))
        let ceiling = LevelGate.levels.firstIndex(of: picker.rank.uppercased()) ?? 0
        for level in LevelGate.levels.dropFirst(ceiling + 1) {
            let tier = picker.bank.groups.filter { !$0.isField && $0.level == level && !picker.hidden.contains($0.id) }.flatMap(\.words)
            for word in tier.shuffled(using: &generator) where WordGame.wordRelay.canUse(word) && seen.insert(word.id).inserted {
                words.append(word)
            }
        }
        return words
    }
}
