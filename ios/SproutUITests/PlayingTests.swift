import XCTest

/// Taps through the app like a player would. Kept few and short: the quiz rules have their own tests.
final class PlayingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDailyRound() throws {
        let app = try launch()
        let round = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "today's round")).firstMatch
        XCTAssertTrue(round.waitForExistence(timeout: 10))
        try check(app, "Start screen")
        round.tap()

        // A wrong answer shows the right one.
        tap(app.buttons["The Bolshoi Theatre"])
        expect(app.staticTexts["Not quite"])
        expect(text(containing: "The answer: Saint Basil's Cathedral", in: app))
        try check(app, "Wrong answer")
        tap(app.buttons["Next question"])

        // The slider has to move before the guess can be confirmed.
        let confirm = app.buttons["Confirm"]
        expect(confirm)
        XCTAssertFalse(confirm.isEnabled)
        let slider = app.descendants(matching: .any)["Your guess"].firstMatch
        let middle = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.5))
        middle.press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)))
        XCTAssertTrue(confirm.isEnabled, "The slider didn't move")
        try check(app, "Number slider")
        confirm.tap()
        expect(text(containing: "The answer: 8,849 metres", in: app))
        tap(app.buttons["Next question"])

        tap(app.buttons["Denmark"])
        expect(app.staticTexts["That's right!"])
        tap(app.buttons["See your result"])
        expect(text(containing: "1 of 3 right", in: app))
        try check(app, "Result")

        // The start screen remembers it.
        app.navigationBars.buttons.firstMatch.tap()
        expect(app.navigationBars["Sprout"])
        expect(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "1 of 3 right")).firstMatch)
    }

    @MainActor
    func testPractice() throws {
        let app = try launch()
        tap(app.buttons["Keep practising"])
        tap(app.buttons["Geography"])
        try check(app, "Topics")
        tap(app.buttons["Start practising"])
        tap(app.buttons["Honshu"])
        expect(app.navigationBars["1 of 1 right"])
        try check(app, "Practice")
        tap(app.buttons["Done"])
        expect(app.navigationBars["Sprout"])
    }

    // MARK: Helpers

    @MainActor
    private func launch() throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launchEnvironment["SPROUT_TEST_QUESTIONS"] = try SampleQuestions.forToday()
        app.launch()
        return app
    }

    /// Keeps a screenshot, and fails if something has no label for VoiceOver or its text is cut off.
    @MainActor
    private func check(_ app: XCUIApplication, _ name: String) throws {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .textClipped])
    }

    @MainActor
    private func tap(_ element: XCUIElement, line: UInt = #line) {
        expect(element, line: line)
        element.tap()
    }

    @MainActor
    private func expect(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Not on the screen: \(element)", line: line)
    }

    @MainActor
    private func text(containing words: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }
}
