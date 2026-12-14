import XCTest

/// Ticket #24 (spec #13): Word Search in the games list, finding words by dragging and by tapping first and last letters,
/// and the results screen. `SC_WORD_SEARCH_FIXTURE` puts each word's first and last cell in its clue's identifier.
final class WordSearchUITests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }

    @MainActor private func launch(arguments: [String] = []) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["SC_SPEAKING_FIXTURE"] = UUID().uuidString
        app.launchEnvironment["SC_WORD_SEARCH_FIXTURE"] = "1"
        app.launchArguments += arguments
        app.launch()
        let pad = app.buttons["navigation.vocabulary"].firstMatch
        if pad.waitForExistence(timeout: 8) { pad.tap() } else { app.tabBars.buttons["Lexicon"].tap() }
        return app
    }

    @MainActor private func reach(_ app: XCUIApplication, _ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 8), "\(element) missing")
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
    }

    @MainActor private func openWordSearch(_ app: XCUIApplication) {
        let games = app.buttons["lexicon.games"]
        reach(app, games); games.tap()
        let entry = app.buttons["games.wordSearch"]
        reach(app, entry)
        XCTAssertTrue(app.buttons["games.gaps"].exists, "AC4: Word Search sits in the games list with Gaps")
        entry.tap()
        XCTAssertTrue(app.descendants(matching: .any)["wordSearch.grid"].waitForExistence(timeout: 8))
    }

    /// Each word: its clue identifier and its first and last cell.
    @MainActor private func words(_ app: XCUIApplication) -> [(clue: String, first: String, last: String)] {
        let clues = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'wordSearch.clue.'"))
        return clues.allElementsBoundByIndex.compactMap { element in
            let parts = element.identifier.split(separator: "@")
            guard parts.count == 2 else { return nil }
            let ends = parts[1].split(separator: "-")
            return (element.identifier, "wordSearch.cell.\(ends[0])", "wordSearch.cell.\(ends[1])")
        }
    }

    @MainActor private func cell(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    @MainActor func testIssue24AC2AC3AC4FindEveryWordByDraggingAndSeeResults() {
        let app = launch()
        openWordSearch(app)
        let hidden = words(app)
        XCTAssertTrue((6...8).contains(hidden.count), "AC1: 6–8 hidden words, each with a clue")
        XCTAssertTrue(cell(app, "wordSearch.cell.0.0").label.contains("row 1, column 1"), "each cell has a label")

        for (index, word) in hidden.enumerated() {
            let first = cell(app, word.first), last = cell(app, word.last)
            XCTAssertTrue(first.isHittable && last.isHittable, "the grid is on screen")
            first.press(forDuration: 0.1, thenDragTo: last)
            if index < hidden.count - 1 {
                let feedback = app.descendants(matching: .any)["wordSearch.feedback"]
                XCTAssertTrue(feedback.waitForExistence(timeout: 2))
                XCTAssertTrue(feedback.label.hasPrefix("Found"), "AC2: a drag along the word finds it")
                XCTAssertEqual(app.descendants(matching: .any)[word.clue].value as? String, "Found", "AC2: its clue is marked found")
            }
        }

        XCTAssertTrue(app.buttons["games.results.done"].waitForExistence(timeout: 8), "AC3/AC4: finding every word shows the results")
        XCTAssertTrue(app.staticTexts["Perfect game."].exists, "AC3: no wrong selection is a perfect game")
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'games.results.word.'"))
        XCTAssertEqual(rows.count, hidden.count, "AC4: every word is listed")
        app.buttons["games.results.done"].tap()
        XCTAssertTrue(app.buttons["games.wordSearch"].waitForExistence(timeout: 8))
    }

    @MainActor func testIssue24AC2TapFirstAndLastLetterAtLargestTextSize() {
        let app = launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        openWordSearch(app)
        let word = try? XCTUnwrap(words(app).first)
        guard let word else { return XCTFail("no hidden word") }
        let first = cell(app, word.first), last = cell(app, word.last)
        XCTAssertTrue(first.isHittable && last.isHittable, "the grid stays usable at the largest text size")
        first.tap()
        XCTAssertEqual(first.value as? String, "Selected")
        last.tap()
        let feedback = app.descendants(matching: .any)["wordSearch.feedback"]
        XCTAssertTrue(feedback.waitForExistence(timeout: 2))
        XCTAssertTrue(feedback.label.hasPrefix("Found"), "AC2: tapping the first and last letter finds the word")
    }
}
