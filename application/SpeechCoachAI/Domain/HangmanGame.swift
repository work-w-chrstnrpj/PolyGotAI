import Foundation

/// Hangman (spec #13, #17): guess one word letter by letter from its meaning. Each wrong new letter is a miss and lets one
/// step of air out of the balloon; a letter already guessed is not a miss. Six misses end the game. A win with no miss is
/// a perfect game. Never grades review cards (ADR-0014).
struct HangmanGame: WordGameRules, Equatable {
    static let game = WordGame.hangman
    static let missLimit = 6
    static let letters: [Character] = Array("abcdefghijklmnopqrstuvwxyz")
    static let lengths = 3...12

    enum Guess: Equatable { case hit, miss, repeated }

    let wordID: String
    let lemma: String
    let meaning: String
    /// The word to guess, lowercased.
    let answer: String
    /// Letters guessed so far, in order, each once.
    private(set) var guessed: [Character] = []

    /// A word can be played when it is one plain word of 3 to 12 letters and its meaning does not give it away.
    static func canUse(_ word: LexiconWord) -> Bool {
        let lower = word.lemma.lowercased()
        return lengths.contains(lower.count) && lower.allSatisfy(letters.contains)
            && !LexiconPracticeBuilder.mentions(word.meaning, word.lemma)
    }

    /// Plays the first word the game can use (the picker has already shuffled them). Nil when none fits.
    init?(words: [LexiconWord]) {
        guard let word = words.first(where: Self.canUse) else { return nil }
        wordID = word.id; lemma = word.lemma; meaning = word.meaning; answer = word.lemma.lowercased()
    }

    var misses: Int { guessed.filter { !answer.contains($0) }.count }
    /// Steps of air left in the balloon, 6 down to 0.
    var airLeft: Int { max(0, Self.missLimit - misses) }
    var isWon: Bool { answer.allSatisfy(guessed.contains) }
    var isLost: Bool { misses >= Self.missLimit }
    var isFinished: Bool { isWon || isLost }
    var score: Int { isWon ? 1 : 0 }
    var isPerfect: Bool { isWon && misses == 0 }
    var results: [WordGameResultRow] {
        isFinished ? [WordGameResultRow(wordID: wordID, lemma: lemma, meaning: meaning, correct: isWon)] : []
    }

    /// The word with unguessed letters as nil, in order.
    var slots: [Character?] { answer.map { guessed.contains($0) ? $0 : nil } }

    func status(of letter: Character) -> Guess? {
        guard guessed.contains(letter) else { return nil }
        return answer.contains(letter) ? .hit : .miss
    }

    /// Guesses one letter (any case). Nil (no move) once the game is over or for anything but a letter a–z.
    @discardableResult
    mutating func guess(_ letter: Character) -> Guess? {
        let lower = Character(letter.lowercased())
        guard !isFinished, Self.letters.contains(lower) else { return nil }
        guard !guessed.contains(lower) else { return .repeated }
        guessed.append(lower)
        return answer.contains(lower) ? .hit : .miss
    }
}
