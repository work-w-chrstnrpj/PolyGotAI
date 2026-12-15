import XCTest

/// Ticket #21 (spec #13): Challenge appears in the games list, and a full game ends on the shared results screen.
final class ChallengeUITests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }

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

    @MainActor func testIssue21AC1AC2AC4FinishChallengeAndSeeResults() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        reach(app, app.buttons["games.challenge"]).tap()
        XCTAssertTrue(app.staticTexts["challenge.prompt"].waitForExistence(timeout: 8), "AC1: a question")
        XCTAssertEqual(app.otherElements["challenge.lives"].label, "3 lives left", "AC2: three lives")
        XCTAssertFalse(barVisible(app), "practice screen hides the tab bar")

        var answered = 0
        while answered < 10 {
            reach(app, app.buttons["challenge.choice.0"]).tap()
            XCTAssertTrue(app.staticTexts["challenge.feedback"].waitForExistence(timeout: 1), "feedback shows at once")
            answered += 1
            let next = reach(app, app.buttons["challenge.next"])
            let last = next.label == "See results"
            next.tap()
            if last { break }
        }

        XCTAssertTrue(app.buttons["games.results.done"].waitForExistence(timeout: 8), "AC4: the results screen")
        let words = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(words.count, answered, "AC4: every question answered is listed")
        XCTAssertGreaterThanOrEqual(answered, 3, "AC2: the game lasts until 10 questions or 0 lives")
        reach(app, app.buttons["games.results.done"]).tap()
        XCTAssertTrue(app.buttons["games.challenge"].waitForExistence(timeout: 8), "AC4: Challenge is in the games list")
        XCTAssertTrue(barVisible(app))
    }
}
