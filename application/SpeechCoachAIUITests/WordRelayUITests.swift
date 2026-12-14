import XCTest

/// Ticket #22 (spec #13): Word Relay in the games list, a short game against the Coach with the real spell checker,
/// and the results screen.
final class WordRelayUITests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }

    /// Common words the on-device spell checker knows, a few per letter, so a turn never needs a repeat.
    private let words: [Character: [String]] = [
        "a": ["anchor", "autumn", "arrow"], "b": ["basket", "bridge", "blanket"], "c": ["candle", "cotton", "castle"],
        "d": ["donkey", "dinner", "desert"], "e": ["engine", "elbow", "evening"], "f": ["forest", "finger", "flower"],
        "g": ["garden", "guitar", "glove"], "h": ["hammer", "harbor", "helmet"], "i": ["island", "insect", "invite"],
        "j": ["jacket", "jungle", "journey"], "k": ["kitchen", "kettle", "kingdom"], "l": ["lemon", "ladder", "lantern"],
        "m": ["mirror", "market", "monkey"], "n": ["needle", "napkin", "number"], "o": ["orange", "office", "oyster"],
        "p": ["pencil", "pocket", "pepper"], "q": ["quilt", "quarter", "question"], "r": ["rabbit", "river", "ribbon"],
        "s": ["saddle", "sugar", "summer"], "t": ["tunnel", "turtle", "timber"], "u": ["umbrella", "uncle", "upper"],
        "v": ["valley", "velvet", "violin"], "w": ["window", "winter", "wagon"], "x": ["xylophone"], "y": ["yellow", "yogurt", "yonder"],
        "z": ["zebra", "zipper", "zero"],
    ]

    @MainActor private func launch() -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["SC_SPEAKING_FIXTURE"] = UUID().uuidString
        app.launch()
        let pad = app.buttons["navigation.vocabulary"].firstMatch
        if pad.waitForExistence(timeout: 8) { pad.tap() } else { app.tabBars.buttons["Lexicon"].tap() }
        return app
    }

    @discardableResult @MainActor private func reach(_ app: XCUIApplication, _ element: XCUIElement) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: 8), "\(element) missing")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        return element
    }

    @MainActor private func barVisible(_ app: XCUIApplication) -> Bool {
        app.tabBars.firstMatch.exists || app.buttons["navigation.learn"].exists
    }

    /// Waits for the learner's turn and returns the Coach's word.
    @MainActor private func coachWord(_ app: XCUIApplication, after previous: String?) -> String {
        let letter = app.staticTexts["relay.letter"]
        let last = app.staticTexts["relay.lastWord"]
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if letter.exists, last.exists, last.label != previous { return last.label }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTFail("the Coach did not play")
        return ""
    }

    @MainActor func testIssue22AC1AC3AC5AC6PlayAShortWordRelayGame() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        reach(app, app.buttons["games.wordRelay"]).tap()
        XCTAssertTrue(app.staticTexts["relay.lastWord"].waitForExistence(timeout: 8), "the Coach opens the chain")
        XCTAssertFalse(barVisible(app), "the tab bar is hidden while playing")
        XCTAssertTrue(app.staticTexts["relay.timer"].exists, "AC2: the turn clock shows")
        XCTAssertTrue(app.buttons["dictation.button"].exists, "the answer field has a dictation button")

        var used = Set<String>()
        var previous: String?
        for _ in 0..<2 {
            let coach = coachWord(app, after: previous)
            used.insert(coach)
            let needed = coach.last { $0.isLetter }!
            let mine = words[needed, default: []].first { !used.contains($0) }!
            used.insert(mine)
            let field = app.textFields["relay.field"]
            field.tap(); field.typeText(mine)
            reach(app, app.buttons["relay.play"]).tap()
            previous = mine
        }

        // A word with the wrong first letter ends the game.
        let coach = coachWord(app, after: previous)
        let needed = coach.last { $0.isLetter }!
        let wrong = words.first { $0.key != needed }!.value[0]
        let field = app.textFields["relay.field"]
        field.tap(); field.typeText(wrong)
        reach(app, app.buttons["relay.play"]).tap()

        XCTAssertTrue(app.buttons["games.results.done"].waitForExistence(timeout: 8), "AC6: the results screen")
        XCTAssertTrue(app.staticTexts["Chain of 5"].exists, "AC4: the score is the chain length")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "doesn't start with \(needed.uppercased())")).firstMatch.exists,
                      "AC1: a one-line reason")
        reach(app, app.buttons["games.results.done"]).tap()
        XCTAssertTrue(app.buttons["games.wordRelay"].waitForExistence(timeout: 8))
    }
}
