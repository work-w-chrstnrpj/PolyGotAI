import XCTest

/// Ticket #25 (spec #13): Crossword in the games list, clue selection, instant checking, finishing and the results screen.
/// `SC_GAME_SEED` fixes the grid, so Play again rebuilds the same crossword: the first game shows every word to learn the
/// answers, the second types them all for a perfect game.
final class CrosswordUITests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }

    @MainActor private func launch() -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["SC_SPEAKING_FIXTURE"] = UUID().uuidString
        app.launchEnvironment["SC_GAME_SEED"] = "crossword-ui-25"
        app.launch()
        let pad = app.buttons["navigation.vocabulary"].firstMatch
        if pad.waitForExistence(timeout: 8) { pad.tap() } else { app.tabBars.buttons["Lexicon"].tap() }
        return app
    }

    @discardableResult @MainActor private func reach(_ app: XCUIApplication, _ element: XCUIElement) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: 8), "\(element) missing")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        for _ in 0..<10 where !element.isHittable { app.swipeDown() }
        return element
    }

    @MainActor private func barVisible(_ app: XCUIApplication) -> Bool {
        app.tabBars.firstMatch.exists || app.buttons["navigation.learn"].exists
    }

    @MainActor private func clue(_ app: XCUIApplication, _ index: Int) -> XCUIElement { app.buttons["crossword.clue.\(index)"] }

    /// Types into the answer field: scrolls back to the top first so the field is clear of the navigation bar.
    @MainActor private func type(_ app: XCUIApplication, _ text: String) {
        for _ in 0..<4 { app.swipeDown() }
        let field = app.textFields["crossword.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the field takes the keyboard")
        field.typeText(text)
    }

    @MainActor func testIssue25AC2AC3AC4FinishCrosswordSeeResults() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        reach(app, app.buttons["games.crossword"]).tap()
        XCTAssertTrue(app.descendants(matching: .any)["crossword.grid"].waitForExistence(timeout: 8), "a crossword grid")
        XCTAssertFalse(barVisible(app), "the tab bar is hidden while playing")
        XCTAssertTrue(app.textFields["crossword.field"].exists && app.buttons["dictation.button"].exists, "typing field with dictation")
        let clues = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'crossword.clue.'"))
        let count = clues.count
        XCTAssertTrue((5...8).contains(count), "AC1: 5–8 words, got \(count)")

        // AC2: selecting a clue highlights it; a wrong word is not solved and says so at once.
        XCTAssertTrue(clue(app, 0).isSelected, "the first clue starts selected")
        reach(app, clue(app, 1)).tap()
        XCTAssertTrue(clue(app, 1).isSelected && !clue(app, 0).isSelected, "AC2: the chosen clue is highlighted")
        type(app, "qqqq\n")
        XCTAssertTrue(app.staticTexts["crossword.feedback"].waitForExistence(timeout: 1), "AC2: checked at once")
        XCTAssertEqual(clue(app, 1).value as? String, "", "a wrong word is not solved")

        // First game: show every word and note the answers.
        var answers: [String] = []
        for index in 0..<count {
            reach(app, clue(app, index)).tap()
            reach(app, app.buttons["crossword.show"]).tap()
            let value = (clue(app, index).value as? String) ?? ""
            XCTAssertTrue(value.hasSuffix("shown"), "Show word fills the word")
            answers.append(value.components(separatedBy: ",").first ?? "")
        }
        reach(app, app.buttons["crossword.results"]).tap()
        XCTAssertTrue(app.buttons["games.results.again"].waitForExistence(timeout: 8), "AC4: the results screen")
        XCTAssertTrue(app.staticTexts["0 of \(count) right"].exists)
        reach(app, app.buttons["games.results.again"]).tap()

        // Second game, same grid: type every word.
        XCTAssertTrue(app.descendants(matching: .any)["crossword.grid"].waitForExistence(timeout: 8))
        for (index, answer) in answers.enumerated() {
            reach(app, clue(app, index)).tap()
            type(app, answer.lowercased() + "\n")
            XCTAssertEqual(clue(app, index).value as? String, "\(answer), solved", "AC2: the right word marks it solved")
            XCTAssertFalse(barVisible(app))
        }
        XCTAssertTrue(app.staticTexts["crossword.feedback"].waitForExistence(timeout: 1), "AC3: solving every word finishes the game")
        reach(app, app.buttons["crossword.results"]).tap()
        XCTAssertTrue(app.staticTexts["\(count) of \(count) right"].waitForExistence(timeout: 8), "AC4: the results screen")
        XCTAssertTrue(app.staticTexts["Perfect game."].exists, "AC3: no wrong entry is a perfect game")
        let words = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(words.count, count, "AC4: every word is listed")
        reach(app, app.buttons["games.results.done"]).tap()
        XCTAssertTrue(app.buttons["games.crossword"].waitForExistence(timeout: 8), "AC4: Crossword is in the games list")
        XCTAssertTrue(barVisible(app))
    }
}
