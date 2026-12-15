import XCTest

/// Ticket #15 (spec #13): the Games entry on the Lexicon home, the games list, a full game of Gaps, results and Add to training.
final class WordGamesUITests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }

    @MainActor private func launch(_ env: [String: String] = [:]) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["SC_SPEAKING_FIXTURE"] = UUID().uuidString
        for (key, value) in env { app.launchEnvironment[key] = value }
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

    @MainActor func testIssue15AC1GamesEntryOpensListWithGaps() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        XCTAssertTrue(app.buttons["games.gaps"].waitForExistence(timeout: 8), "AC1: the games list shows Gaps")
        XCTAssertTrue(app.buttons["games.pack"].exists, "AC2: a pack can be chosen")
        for game in ["timedQuiz", "challenge", "hangman", "wordRelay", "wordSearch", "crossword"] {
            XCTAssertTrue(app.buttons["games.\(game)"].exists, "all seven games are listed")
        }
        XCTAssertTrue(barVisible(app), "the games list keeps the tab bar")
    }

    @MainActor func testIssue15AC3AC4AC5AC6FinishGapsSeeResultsAndAddToTraining() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        reach(app, app.buttons["games.gaps"]).tap()
        XCTAssertTrue(app.staticTexts["gaps.sentence"].waitForExistence(timeout: 8), "AC3: a sentence with a gap")
        XCTAssertFalse(barVisible(app), "AC6: the tab bar is hidden while playing")
        XCTAssertTrue(app.textFields["gaps.field"].exists, "AC3: a typing field")
        XCTAssertTrue(app.buttons["dictation.button"].exists, "AC3: the field has a dictation button")

        // First word typed (always wrong, so there is a missed word), the rest chosen.
        let field = app.textFields["gaps.field"]
        field.tap(); field.typeText("zzzz\n")
        XCTAssertTrue(app.staticTexts["gaps.feedback"].waitForExistence(timeout: 1), "AC3: feedback shows at once")
        reach(app, app.buttons["gaps.next"]).tap()
        for _ in 1..<10 {
            reach(app, app.buttons["gaps.showChoices"]).tap()
            reach(app, app.buttons["gaps.choice.0"]).tap()
            XCTAssertTrue(app.staticTexts["gaps.feedback"].waitForExistence(timeout: 1), "AC3: feedback shows at once")
            XCTAssertFalse(barVisible(app), "AC6")
            reach(app, app.buttons["gaps.next"]).tap()
        }

        XCTAssertTrue(app.buttons["games.results.done"].waitForExistence(timeout: 8), "AC4: the results screen")
        let words = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(words.count, 10, "AC4: every word is listed")
        XCTAssertFalse(barVisible(app), "AC6: results are part of the game")
        let add = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.add.'")).firstMatch
        reach(app, add)
        let id = add.identifier.replacingOccurrences(of: "games.results.add.", with: "")
        add.tap()
        XCTAssertTrue(app.descendants(matching: .any)["games.results.inTraining.\(id)"].waitForExistence(timeout: 5), "AC4: Add to training")

        reach(app, app.buttons["games.results.done"]).tap()
        XCTAssertTrue(app.buttons["games.gaps"].waitForExistence(timeout: 8))
        XCTAssertTrue(barVisible(app), "the tab bar returns on the games list")
    }

    // MARK: Hangman (#17)

    @MainActor func testIssue17AC1AC2AC3AC4FinishHangmanSeeResults() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        reach(app, app.buttons["games.hangman"]).tap()
        XCTAssertTrue(app.staticTexts["hangman.meaning"].waitForExistence(timeout: 8), "AC1: the meaning is shown")
        XCTAssertFalse(barVisible(app), "the tab bar is hidden while playing")
        XCTAssertEqual(app.textFields.count, 0, "letter buttons, no typing field")
        let balloon = app.descendants(matching: .any)["hangman.balloon"]
        XCTAssertTrue(balloon.exists)
        XCTAssertEqual(balloon.label, "Balloon, 6 of 6 steps of air left", "AC3: described for VoiceOver")

        // Common letters first; the game ends with a win or with the sixth miss.
        for letter in "etaoinshrdlcumwfgypbvkjxqz" {
            if app.buttons["hangman.results"].exists { break }
            let key = reach(app, app.buttons["hangman.letter.\(letter)"])
            if key.isEnabled { key.tap() }
        }
        XCTAssertTrue(app.staticTexts["hangman.feedback"].waitForExistence(timeout: 5), "AC1/AC2: the game ends")
        XCTAssertTrue(balloon.label.hasPrefix("Balloon"), "AC3")
        reach(app, app.buttons["hangman.results"]).tap()
        XCTAssertTrue(app.buttons["games.results.done"].waitForExistence(timeout: 8), "AC4: the results screen")
        let words = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(words.count, 1, "AC4: the word is listed")
        reach(app, app.buttons["games.results.done"]).tap()
        XCTAssertTrue(app.buttons["games.hangman"].waitForExistence(timeout: 8), "AC4: Hangman is in the games list")
    }

    // MARK: Slice 1 automation (#19)

    @MainActor private func openTab(_ app: XCUIApplication, _ id: String, _ title: String) {
        let pad = app.buttons["navigation.\(id)"].firstMatch
        if pad.waitForExistence(timeout: 8) { pad.tap() } else { app.tabBars.buttons[title].tap() }
    }

    @MainActor private func back(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// Reads the XP balance on Level and badges (opened from Today), then goes back.
    @MainActor private func xpBalance(_ app: XCUIApplication) -> String {
        openTab(app, "today", "Today")
        reach(app, app.buttons["rewards.open"]).tap()
        let balance = app.staticTexts["rewards.balance"]
        XCTAssertTrue(balance.waitForExistence(timeout: 10), "Level and badges shows the XP balance")
        let label = balance.label
        XCTAssertTrue(label.contains("XP"), label)
        back(app)
        XCTAssertTrue(app.buttons["rewards.open"].waitForExistence(timeout: 8))
        return label
    }

    /// #19 AC3 and AC4: quitting a game part way through (Back) gives no XP; the tab bar is hidden in the game and returns after leaving.
    @MainActor func testIssue19AC3AC4QuitGameKeepsXPAndTabBarReturns() {
        let app = launch(["SC_REWARD_FIXTURE": "1"])   // a synthetic finished lesson, so the balance is not zero
        let before = xpBalance(app)

        openTab(app, "vocabulary", "Lexicon")
        reach(app, app.buttons["lexicon.games"]).tap()
        XCTAssertTrue(app.buttons["games.gaps"].waitForExistence(timeout: 8))
        XCTAssertTrue(barVisible(app), "AC4: the games list keeps the tab bar")
        reach(app, app.buttons["games.gaps"]).tap()
        XCTAssertTrue(app.staticTexts["gaps.sentence"].waitForExistence(timeout: 8))
        XCTAssertFalse(barVisible(app), "AC4: the tab bar is hidden in a game")

        // Answer two words, one wrong and one chosen, then quit with Back before the game ends.
        let field = app.textFields["gaps.field"]
        field.tap(); field.typeText("zzzz\n")
        XCTAssertTrue(app.staticTexts["gaps.feedback"].waitForExistence(timeout: 2))
        reach(app, app.buttons["gaps.next"]).tap()
        reach(app, app.buttons["gaps.showChoices"]).tap()
        reach(app, app.buttons["gaps.choice.0"]).tap()
        XCTAssertTrue(app.staticTexts["gaps.feedback"].waitForExistence(timeout: 2))
        XCTAssertFalse(barVisible(app), "AC4: still hidden while playing")
        XCTAssertFalse(app.buttons["games.results.done"].exists, "the game is not finished")
        back(app)

        XCTAssertTrue(app.buttons["games.gaps"].waitForExistence(timeout: 8), "AC3: Back leaves the game")
        XCTAssertTrue(barVisible(app), "AC4: the tab bar returns after leaving the game")

        XCTAssertEqual(xpBalance(app), before, "AC3: a quit game gives no XP")
    }
}
