import SwiftUI

/// Games (spec #13): the word games the learner can play, with a choice of where the words come from.
/// Only finished games are listed (`WordGame.listed`). This list keeps the tab bar; game screens hide it.
struct WordGamesView: View {
    var storage: LearnerStorageController
    var bank: LexiconBank = LexiconBankLoader.bundled
    /// nil: the learner's own words (training words, then their Rank).
    @State private var pack: String?
    @State private var hidden: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.l) {
                Text("Play with the words you are learning.").foregroundStyle(Kit.secondary)
                KitDropdown(caption: "Words from", value: packTitle, identifier: "games.pack") {
                    Picker("Words from", selection: $pack) {
                        Text("Your words").tag(String?.none)
                        ForEach(packs) { group in Text(group.title).tag(Optional(group.id)) }
                    }
                }
                ForEach(WordGame.listed) { game in
                    NavigationLink { WordGameScreen(game: game, storage: storage, bank: bank, pack: pack) } label: {
                        KitCard { KitContentRow(symbol: game.symbol, title: game.title, detail: game.tagline, showsChevron: true) }
                    }
                    .buttonStyle(.kitCard).accessibilityIdentifier("games.\(game.rawValue)")
                }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(Kit.canvas(storage.preferences.background))
        .foregroundStyle(Kit.ink)
        .navigationTitle("Games")
        .onAppear { hidden = (try? storage.repository?.lexiconState().hidden) ?? [] }
    }

    private var packs: [LexiconGroup] { bank.groups.filter { !hidden.contains($0.id) } }
    private var packTitle: String { pack.flatMap { bank.group(id: $0)?.title } ?? "Your words" }
}

/// Opens the screen for one game. New games add a case here.
struct WordGameScreen: View {
    var game: WordGame
    var storage: LearnerStorageController
    var bank: LexiconBank
    var pack: String?

    var body: some View {
        switch game {
        case .timedQuiz: TimedQuizGameView(storage: storage, bank: bank, pack: pack)
        case .challenge: ChallengeGameView(storage: storage, bank: bank, pack: pack)
        case .hangman: HangmanGameView(storage: storage, bank: bank, pack: pack)
        case .gaps: GapsGameView(storage: storage, bank: bank, pack: pack)
        case .wordRelay: WordRelayGameView(storage: storage, bank: bank, pack: pack)
        case .wordSearch: WordSearchGameView(storage: storage, bank: bank, pack: pack)
        case .crossword: CrosswordGameView(storage: storage, bank: bank, pack: pack)
        default: EmptyView()
        }
    }
}
