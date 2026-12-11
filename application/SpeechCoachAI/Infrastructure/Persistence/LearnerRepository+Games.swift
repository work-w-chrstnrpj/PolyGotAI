import Foundation

/// Word games (spec #13, ADR-0014): the game log and game XP. Games never touch review cards.
extension LearnerRepository {
    func gameLog() throws -> GameLog { try document().games ?? GameLog() }

    /// Saves a finished word game in one write: the game record, the lifetime counts and the flat game XP.
    /// `write` then reconciles the ledger and evaluates awards in the same save.
    /// A game counts as perfect only when its `minimumPerfectScore` is met.
    /// Returns nil and changes nothing when this game was already finished. A quit game does not call this.
    /// If the clock moved backward, the game is still saved but earns no XP (clock problems never block practice).
    @discardableResult
    func finishGame(id: UUID, game: WordGame, score: Int, perfect: Bool, wordIDs: [String], epoch: UUID) throws -> GameRecord? {
        guard try learningDataEpoch() == epoch else { throw LearnerStorageError.staleVersion }
        var stored = try document()
        let source = WordGameRewards.source(id)
        guard !(stored.rewards?.transactions.contains { $0.source == source } ?? false) else { return nil }
        let now = try effectiveNow()
        var seen = Set<String>()
        let words = Array(wordIDs.filter { seen.insert($0).inserted }.prefix(WordGameRewards.wordLimit))
        let record = GameRecord(id: id, game: game, date: now, score: max(0, score), perfect: perfect && score >= game.minimumPerfectScore, wordIDs: words)
        var log = stored.games ?? GameLog()
        guard log.record(record) else { return nil }
        var ledger = try stored.rewards ?? RewardLedger(epoch: epoch, startedAt: now)
        let before = ledger
        do { try ledger.credit(source: source, activity: source, kind: "exercise", day: RewardPolicy.day(now), now: now, reason: WordGameRewards.reason) }
        catch RewardError.clockChanged {}
        if ledger != before { ledger.revision += 1 }
        stored.games = log
        stored.rewards = ledger
        try write(stored)
        return record
    }
}
