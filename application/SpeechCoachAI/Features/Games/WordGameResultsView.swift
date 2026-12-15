import SwiftUI

/// The results screen every word game shares: the score, every word with its meaning, and Add to training on missed words.
/// Add to training enrols a word only when it has no review card, and never grades one (ADR-0014).
struct WordGameResultsView: View {
    var game: WordGame
    var title: String
    var detail: String?
    var rows: [WordGameResultRow]
    var storage: LearnerStorageController
    var bank: LexiconBank
    var onAgain: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var added: Set<String> = []
    @State private var inTraining: Set<String> = []
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Kit.Space.l) {
                HeroCard(eyebrow: game.title, title: title, detail: detail) {
                    Button("Play again", action: onAgain).buttonStyle(KitPrimaryButtonStyle()).accessibilityIdentifier("games.results.again")
                    Button("Done") { dismiss() }.buttonStyle(KitSecondaryButtonStyle()).accessibilityIdentifier("games.results.done")
                }
                SectionHeader(title: "Words")
                ForEach(rows) { row in
                    KitCard {
                        HStack(alignment: .firstTextBaseline, spacing: Kit.Space.m) {
                            Image(systemName: row.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(row.correct ? Kit.success : Kit.error).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: Kit.Space.xs) {
                                Text(row.lemma).font(Kit.Fonts.rowTitle)
                                Text(row.meaning).font(Kit.Fonts.detail).foregroundStyle(Kit.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(row.lemma), \(row.correct ? "right" : "missed"). \(row.meaning)")
                        .accessibilityIdentifier("games.results.word.\(row.wordID)")
                        if !row.correct { trainingAction(row) }
                    }
                }
                if let message { Text(message).foregroundStyle(Kit.error) }
            }
            .padding(20).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .onAppear(perform: loadTraining)
    }

    @ViewBuilder private func trainingAction(_ row: WordGameResultRow) -> some View {
        if added.contains(row.wordID) || inTraining.contains(row.wordID) {
            Label(added.contains(row.wordID) ? "Added" : "In training", systemImage: "checkmark")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Kit.accent)
                .accessibilityIdentifier("games.results.inTraining.\(row.wordID)")
        } else {
            Button("Add to training") { add(row) }
                .buttonStyle(KitTextButtonStyle()).accessibilityIdentifier("games.results.add.\(row.wordID)")
        }
    }

    private func loadTraining() {
        guard let repository = storage.repository else { return }
        inTraining = Set(rows.filter { row in bank.word(id: row.wordID).map { (try? repository.isInTraining($0)) == true } ?? false }.map(\.wordID))
    }

    private func add(_ row: WordGameResultRow) {
        do {
            guard let repository = storage.repository, let word = bank.word(id: row.wordID) else { throw LearnerStorageError.unavailable }
            if try repository.addToTraining(word, bankVersion: LexiconBankLoader.bankVersion) { added.insert(row.wordID) } else { inTraining.insert(row.wordID) }
            message = nil
        } catch { message = "This word could not be added." }
    }
}
