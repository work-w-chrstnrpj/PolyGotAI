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

    /// Saves a game the learner finished. A quit game (unfinished, or finished with no learner move) saves nothing and
    /// returns nil.
    @discardableResult
    func finishGame<Rules: WordGameRules>(_ rules: Rules, id: UUID, epoch: UUID) throws -> GameRecord? {
        guard rules.isFinished, rules.hasLearnerMove else { return nil }
        return try finishGame(id: id, game: Rules.game, score: rules.score, perfect: rules.isPerfect, wordIDs: rules.wordIDs, epoch: epoch)
    }

    /// Whether a bank word is in Daily Training: an enrolment in review, or a review card.
    func isInTraining(_ word: LexiconWord) throws -> Bool {
        let stored = try document()
        return stored.vocabularyEnrollments.contains { $0.itemId == word.itemId && $0.senseId == LexiconWord.senseId && $0.inReview }
            || stored.reviewCards.contains { $0.itemId == word.itemId && $0.senseId == LexiconWord.senseId }
    }

    /// Add to training from a results screen: puts the word in Daily Training through the Lexicon enrolment path only when it
    /// is not there yet (a word saved but not in review is turned on). Never grades a card. Returns whether the word was added.
    @discardableResult
    func addToTraining(_ word: LexiconWord, bankVersion: String) throws -> Bool {
        guard try !isInTraining(word) else { return false }
        if let saved = try document().vocabularyEnrollments.first(where: { $0.itemId == word.itemId && $0.senseId == LexiconWord.senseId }) {
            try addCollectedVocabularyToReview(saved)
            return true
        }
        return try !startLexiconWords([word], bankVersion: bankVersion).isEmpty
    }
}
