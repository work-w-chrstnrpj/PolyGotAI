import UIKit

/// The app's word checker for Word Relay: the on-device US English spell checker (`UITextChecker`). Works offline.
struct SpellCheckWordChecker: WordChecker {
    var language = "en_US"

    func isWord(_ word: String) -> Bool {
        guard !word.isEmpty, word.allSatisfy({ $0.isLetter || $0 == "'" }) else { return false }
        let range = NSRange(location: 0, length: (word as NSString).length)
        let miss = UITextChecker().rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language)
        return miss.location == NSNotFound
    }
}
