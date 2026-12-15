import Foundation
import Testing
@testable import SpeechCoachAI

/// Word game badges (#18, spec #13): worked out from the game log's lifetime counts.
@Suite(.serialized)
struct WordGameBadgeTests {
    private let now = Date(timeIntervalSince1970: 1_792_800_000)

    private func ledger() -> RewardLedger { RewardLedger(epoch: UUID(), startedAt: now) }

    private func inputs(_ tallies: [WordGame: GameTally]) -> AwardInputs {
        AwardInputs(journeys: [], course: [], tracks: [], watched: [:], activities: [], legacyFeedback: [],
                    customTopicCount: 0, wordsInAction: 0, gameTallies: tallies)
    }

    private func evaluate(_ value: inout RewardLedger, _ tallies: [WordGame: GameTally]) {
        AwardEvaluator.evaluate(&value, inputs(tallies), now: now)
    }

    private func tiers(_ value: RewardLedger, _ family: String) -> [Int] {
        value.awards.filter { $0.family == family }.compactMap(\.tier).sorted()
    }

    private func family(_ id: String) throws -> AwardFamily { try #require(AwardFamily.catalog.first { $0.id == id }) }

    private var everyGameMaxed: [WordGame: GameTally] {
        Dictionary(uniqueKeysWithValues: WordGame.allCases.map { ($0, GameTally(finished: 100, perfect: 25)) })
    }

    @Test("word-games/18#AC1 each game's badge is earned at 5, 25 and 100 finished games, not at 4, 24 or 99",
          arguments: WordGame.allCases)
    func gameBadgeTiersAtTheBoundary(game: WordGame) throws {
        let id = try #require(AwardEvaluator.wordGameFamilies[game])
        let cases: [(Int, [Int])] = [(4, []), (5, [5]), (24, [5]), (25, [5, 25]), (99, [5, 25]), (100, [5, 25, 100])]
        for (count, expected) in cases {
            var value = ledger()
            evaluate(&value, [game: GameTally(finished: count)])
            #expect(tiers(value, id) == expected, "\(game) at \(count)")
            #expect(Set(value.awards.map(\.family)).isSubset(of: [id]), "only \(game)'s badge at \(count)")
        }
        let entry = try family(id)
        #expect(entry.tiers == [5, 25, 100] && entry.filename.isEmpty && entry.symbol?.isEmpty == false)
        #expect(entry.availability == "personalUseParticipation" && entry.collectible)
    }

    @Test("word-games/18#AC1 the seven game badges are distinct catalog families")
    func sevenDistinctGameFamilies() {
        #expect(AwardEvaluator.wordGameFamilies.count == WordGame.allCases.count)
        #expect(Set(AwardEvaluator.wordGameFamilies.values).count == 7)
    }

    @Test("word-games/18#AC2 Played all seven is earned once every game has at least one finished game")
    func playedAllSeven() throws {
        let id = AwardEvaluator.playedAllGamesFamily
        var tallies = Dictionary(uniqueKeysWithValues: WordGame.allCases.map { ($0, GameTally(finished: 1)) })
        tallies[.crossword] = GameTally()
        var value = ledger()
        evaluate(&value, tallies)
        #expect(!value.awards.contains { $0.family == id }, "six of seven is not enough")
        tallies[.crossword] = GameTally(finished: 1)
        evaluate(&value, tallies)
        let award = try #require(value.awards.first { $0.family == id })
        #expect(award.tier == nil)
        let entry = try family(id)
        #expect(entry.tiers == nil && entry.filename.isEmpty && entry.symbol?.isEmpty == false)
    }

    @Test("word-games/18#AC3 Perfect game is earned at 1, 10 and 25 perfect games across all games")
    func perfectGameAcrossAllGames() throws {
        let id = AwardEvaluator.perfectGameFamily
        func spread(_ total: Int) -> [WordGame: GameTally] {
            var tallies: [WordGame: GameTally] = [:]
            for index in 0..<total {
                let game = WordGame.allCases[index % WordGame.allCases.count]
                tallies[game, default: GameTally()].perfect += 1
                tallies[game, default: GameTally()].finished += 1
            }
            return tallies
        }
        let cases: [(Int, [Int])] = [(0, []), (1, [1]), (9, [1]), (10, [1, 10]), (24, [1, 10]), (25, [1, 10, 25])]
        for (count, expected) in cases {
            var value = ledger()
            evaluate(&value, spread(count))
            #expect(tiers(value, id) == expected, "\(count) perfect games")
        }
        var value = ledger()
        evaluate(&value, [.hangman: GameTally(finished: 30, perfect: 0)])
        #expect(tiers(value, id).isEmpty, "finished games that were not perfect do not count")
        #expect(try family(id).tiers == [1, 10, 25])
    }

    @Test("word-games/18#AC4 an earned badge is never awarded twice and never taken back")
    func earnedOnceAndKept() {
        var value = ledger()
        evaluate(&value, everyGameMaxed)
        let earned = value.awards
        #expect(earned.count == 7 * 3 + 1 + 3)
        evaluate(&value, everyGameMaxed)
        #expect(value.awards == earned, "evaluating again awards nothing new")
        evaluate(&value, [:])
        #expect(value.awards == earned, "lower counts never take a badge back")
    }

    @Test("word-games/18#AC5 game badges stay hidden until their games are shown in the games list")
    func hiddenUntilListed() throws {
        let empty = ledger()
        let allGames = Set(WordGame.allCases)
        for (game, id) in AwardEvaluator.wordGameFamilies {
            let entry = try family(id)
            #expect(!entry.isShown(in: empty, listedGames: []))
            #expect(entry.isShown(in: empty, listedGames: [game]))
            #expect(!entry.isShown(in: empty, listedGames: allGames.subtracting([game])))
        }
        let all = try family(AwardEvaluator.playedAllGamesFamily)
        #expect(!all.isShown(in: empty, listedGames: allGames.subtracting([.crossword])))
        #expect(all.isShown(in: empty, listedGames: allGames))
        let perfect = try family(AwardEvaluator.perfectGameFamily)
        #expect(!perfect.isShown(in: empty, listedGames: []))
        #expect(perfect.isShown(in: empty, listedGames: [.gaps]))
        // Hidden even once earned while its game is not listed.
        var earned = ledger()
        evaluate(&earned, everyGameMaxed)
        #expect(!all.isShown(in: earned, listedGames: []))
        // The app's own list decides by default: today it lists no game, so all nine are hidden.
        for id in AwardEvaluator.wordGameBadgeFamilies {
            let entry = try family(id)
            #expect(entry.isShown(in: empty) == entry.isShown(in: empty, listedGames: Set(WordGame.listed)), "\(id)")
        }
    }

    @Test("word-games/18#AC5 existing badges are unchanged")
    func existingBadgesUnchanged() throws {
        let catalog = AwardFamily.catalog
        let new = Set(AwardEvaluator.wordGameBadgeFamilies)
        #expect(new.count == 9 && new.isSubset(of: Set(catalog.map(\.id))))
        #expect(catalog.count == 97 + 9)
        let empty = ledger()
        for entry in catalog where !new.contains(entry.id) {
            #expect(entry.isShown(in: empty, listedGames: []) == entry.isShown(in: empty, listedGames: Set(WordGame.allCases)), "\(entry.id)")
        }
        var value = ledger()
        evaluate(&value, everyGameMaxed)
        #expect(Set(value.awards.map(\.family)).isSubset(of: new), "game counts earn no other badge")
    }

    @Test("word-games/18#AC6 the achievement catalog doc lists the new badges")
    func catalogDocListsTheNewBadges() throws {
        let doc = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/product-specification/achievement-catalog.md")
        let text = try String(contentsOf: doc, encoding: .utf8)
        for id in AwardEvaluator.wordGameBadgeFamilies {
            let entry = try family(id)
            let symbol = try #require(entry.symbol)
            #expect(text.contains("| \(id) | \(entry.title) |") && text.contains("`\(symbol)`"), "\(id) is missing from the doc")
        }
    }

    @Test("word-games/18#AC5 each game badge has one listing requirement: its game, all seven or any one")
    func oneRequirementPerBadge() {
        for (game, id) in AwardEvaluator.wordGameFamilies { #expect(AwardEvaluator.gameBadgeRequirement(id) == .one(game)) }
        #expect(AwardEvaluator.gameBadgeRequirement(AwardEvaluator.playedAllGamesFamily) == .all)
        #expect(AwardEvaluator.gameBadgeRequirement(AwardEvaluator.perfectGameFamily) == .any)
        #expect(AwardEvaluator.wordGameBadgeFamilies.allSatisfy { AwardEvaluator.gameBadgeRequirement($0) != nil })
        for other in AwardFamily.catalog.map(\.id) where !AwardEvaluator.wordGameBadgeFamilies.contains(other) {
            #expect(AwardEvaluator.gameBadgeRequirement(other) == nil, "\(other)")
        }
        let all = Set(WordGame.allCases)
        #expect(GameBadgeRequirement.one(.gaps).isMet(listed: [.gaps]) && !GameBadgeRequirement.one(.gaps).isMet(listed: [.hangman]))
        #expect(GameBadgeRequirement.all.isMet(listed: all) && !GameBadgeRequirement.all.isMet(listed: all.subtracting([.gaps])))
        #expect(GameBadgeRequirement.any.isMet(listed: [.crossword]) && !GameBadgeRequirement.any.isMet(listed: []))
    }

    @Test("word-games/18#AC5 recent badges and the celebration list leave out an earned badge whose game is not listed")
    func earnedButUnlistedBadgeIsLeftOutOfAwardLists() {
        var value = ledger()
        value.award("AW-TT-01", now: now, evidence: ["timed"])
        evaluate(&value, [.gaps: GameTally(finished: 5)])
        #expect(value.awards.map(\.family) == ["AW-TT-01", "AW-WG-04"])
        let hidden = AwardFamily.shownAwards(value.awards, in: value, listedGames: [])
        #expect(hidden.map(\.family.id) == ["AW-TT-01"])
        let listed = AwardFamily.shownAwards(value.awards, in: value, listedGames: [.gaps])
        #expect(listed.map(\.family.id) == ["AW-TT-01", "AW-WG-04"] && listed.last?.award.tier == 5)
    }

    @Test("word-games/18#AC1 finishing games through the repository earns the game and perfect badges")
    func finishingGamesThroughTheRepositoryEarnsBadges() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("GAMEBADGES-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LearnerRepository(root: root, now: { now }, uptime: { 0 }, protectedDataAvailable: { true })
        func finish(perfect: Bool) throws {
            try repo.finishGame(id: UUID(), game: .gaps, score: 3, perfect: perfect, wordIDs: ["w"], epoch: repo.learningDataEpoch())
        }
        for _ in 0..<4 { try finish(perfect: false) }
        #expect(try tiers(repo.rewardLedger(), "AW-WG-04").isEmpty, "4 finished games earn nothing")
        try finish(perfect: true)
        let value = try repo.rewardLedger()
        #expect(tiers(value, "AW-WG-04") == [5])
        #expect(tiers(value, AwardEvaluator.perfectGameFamily) == [1])
        // Shown once Gaps is in the games list.
        let shown = AwardFamily.shownAwards(value.awards, in: value, listedGames: [.gaps]).map(\.family.id)
        #expect(Set(shown).isSuperset(of: ["AW-WG-04", AwardEvaluator.perfectGameFamily]))
    }
}
