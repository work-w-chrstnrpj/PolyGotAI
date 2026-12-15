import XCTest

/// Ticket #16 (spec #13): Timed Quiz from the games list through a finished game to the shared results screen.
final class TimedQuizUITests: XCTestCase {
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

    @MainActor func testIssue16AC1AC2AC3AC4FinishTimedQuizAndSeeResults() {
        let app = launch()
        reach(app, app.buttons["lexicon.games"]).tap()
        XCTAssertTrue(app.buttons["games.timedQuiz"].waitForExistence(timeout: 8), "AC4: Timed Quiz is in the games list")
        reach(app, app.buttons["games.timedQuiz"]).tap()
        reach(app, app.buttons["quiz.start"]).tap()

        XCTAssertTrue(app.staticTexts["quiz.meaning"].waitForExistence(timeout: 8), "AC2: a meaning")
        XCTAssertTrue(app.staticTexts["quiz.timer"].exists, "AC1: the countdown")
        XCTAssertFalse(barVisible(app), "the tab bar is hidden while playing")
        for index in 0..<4 { XCTAssertTrue(app.buttons["quiz.choice.\(index)"].exists, "AC2: four choices") }
        XCTAssertFalse(app.buttons["quiz.choice.4"].exists, "AC2: only four choices")

        // Answer three words, then let the screen's own clock run out.
        let done = app.buttons["games.results.done"]
        for answered in 0..<3 {
            let choice = app.buttons["quiz.choice.0"]
            XCTAssertTrue(choice.waitForExistence(timeout: 3))
            for _ in 0..<20 where !choice.isEnabled { _ = done.waitForExistence(timeout: 0.2) }
            let meaning = app.staticTexts["quiz.meaning"]
            let before = meaning.label
            choice.tap()
            // The countdown redraws every 0.2 s, so XCUITest's wait for an idle app can outlast the 0.6 s feedback.
            // Here we check the answer landed (feedback or the next meaning); the 0.3 s rule is timed in TimedQuizGameTests.
            let feedback = app.descendants(matching: .any)["quiz.feedback"].firstMatch
            let answeredPredicate = NSPredicate { _, _ in feedback.exists || (meaning.exists && meaning.label != before) }
            expectation(for: answeredPredicate, evaluatedWith: nil)
            waitForExpectations(timeout: 3)
            XCTAssertTrue(feedback.exists || meaning.label != before, "AC2: the answer is marked (\(answered))")
        }
        XCTAssertFalse(done.waitForExistence(timeout: 30), "AC1: still playing well before 60 seconds")
        XCTAssertTrue(done.waitForExistence(timeout: 45), "AC1: the game ends at 60 seconds")
        XCTAssertTrue(app.staticTexts["Time is up."].exists, "AC1: ended by the clock")
        XCTAssertTrue(done.waitForExistence(timeout: 8), "AC1/AC4: the game ends and the results screen shows")
        let header = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' right'")).firstMatch
        XCTAssertTrue(header.exists, "AC3: the score")
        let words = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(words.count, 3, "AC4: every word answered is listed")
        XCTAssertFalse(barVisible(app), "results are part of the game")

        reach(app, done).tap()
        XCTAssertTrue(app.buttons["games.timedQuiz"].waitForExistence(timeout: 8))
        XCTAssertTrue(barVisible(app), "the tab bar returns on the games list")
    }
}
