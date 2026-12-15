import Foundation

// MARK: Word games (spec #13, ADR-0014)

/// The seven word games under Games in the Lexicon tab. Games are practice: they never grade review cards.
enum WordGame: String, Codable, CaseIterable, Identifiable {
    case timedQuiz, challenge, hangman, gaps, wordRelay, wordSearch, crossword
    var id: String { rawValue }

    /// Lowest score a perfect game needs (glossary "perfect game"): Timed Quiz 10 correct, Word Relay a 20-word chain.
    var minimumPerfectScore: Int {
        switch self {
        case .timedQuiz: 10
        case .wordRelay: 20
        case .challenge, .hangman, .gaps, .wordSearch, .crossword: 0
        }
    }

    /// The games shown in the Lexicon games list, in list order. The one place that decides which games are out:
    /// a game's badges stay hidden until it is listed here (#18). Add a game when its screen ships.
    static let listed: [WordGame] = [.timedQuiz, .challenge, .hangman, .gaps, .wordRelay, .wordSearch, .crossword]
}

/// One finished word game. A quit game has no record.
struct GameRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var game: WordGame
    var date: Date
    var score: Int
    /// A perfect game (glossary): no wrong answer or miss, plus the game's own minimum where it has one.
    var perfect: Bool
    /// Lexicon word ids met in the game.
    var wordIDs: [String]
}

/// Lifetime counts for one game. They keep counting after old records leave the log.
struct GameTally: Codable, Equatable {
    var finished = 0
    var perfect = 0
}

/// The learner's game log: the newest `recordLimit` game records plus lifetime counts per game.
/// Stored as an optional field in the learner document (no migration).
struct GameLog: Codable, Equatable {
    static let recordLimit = 1_000

    /// Oldest first.
    var records: [GameRecord] = []
    /// Lifetime counts keyed by `WordGame.rawValue`.
    var tallies: [String: GameTally] = [:]

    private enum CodingKeys: String, CodingKey { case records, tallies }

    init(records: [GameRecord] = [], tallies: [String: GameTally] = [:]) {
        self.records = records
        self.tallies = tallies
    }

    /// Skips records this build can't read (for example a game from a newer build), so one record never stops
    /// the learner document from loading. Tallies are kept as stored.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tallies = try container.decodeIfPresent([String: GameTally].self, forKey: .tallies) ?? [:]
        records = []
        guard container.contains(.records) else { return }
        var list = try container.nestedUnkeyedContainer(forKey: .records)
        while !list.isAtEnd {
            if let record = try? list.decode(GameRecord.self) { records.append(record) }
            else { _ = try list.decode(SkippedRecord.self) }
        }
    }

    private struct SkippedRecord: Decodable {}

    func tally(_ game: WordGame) -> GameTally { tallies[game.rawValue] ?? GameTally() }

    /// Saves a finished game and counts it. Returns false (and changes nothing) when this game id is already saved.
    @discardableResult
    mutating func record(_ record: GameRecord) -> Bool {
        guard !records.contains(where: { $0.id == record.id }) else { return false }
        records.append(record)
        if records.count > Self.recordLimit { records.removeFirst(records.count - Self.recordLimit) }
        var tally = tally(record.game)
        tally.finished += 1
        if record.perfect { tally.perfect += 1 }
        tallies[record.game.rawValue] = tally
        return true
    }
}

/// XP for word games: every finished game pays one full-credit `exercise` credit (10 XP, the same as one Lexicon training credit).
/// Each game has its own source and activity, so it is always full credit and paid once. No perfect bonus, nothing for quitting.
enum WordGameRewards {
    static let reason = "Finished a word game"
    /// Most word ids kept per record, so 1,000 records stay small inside the learner document.
    static let wordLimit = 100
    static func source(_ id: UUID) -> String { "game/\(id.uuidString)" }
}
