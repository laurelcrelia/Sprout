import XCTest

/// Taps through the app like a player would. Kept few and short: the quiz rules have their own tests.
final class PlayingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Shows where a test stopped, in Xcode and on the pull request.
    @MainActor
    override func tearDown() async throws {
        guard let testRun, !testRun.hasSucceeded else { return }
        keepScreenshot(XCUIScreen.main.screenshot(), "Where it failed")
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

        // A tap on the map only places a pin. Nothing is checked until Check.
        let checkButton = app.buttons["Check"]
        expect(checkButton)
        XCTAssertFalse(checkButton.isEnabled)
        let map = app.maps.firstMatch
        expect(map)
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        // The map first waits a moment to see if the tap is part of a double tap, which zooms.
        XCTAssertTrue(checkButton.wait(for: \.isEnabled, toEqual: true, timeout: 5), "The pin wasn't placed")
        XCTAssertFalse(text(containing: "km away", in: app).exists)
        checkButton.tap()
        expect(text(containing: "km away", in: app))
        tap(app.buttons["Next question"])

        tap(app.buttons["Denmark"])
        expect(app.staticTexts["That's right!"])
        tap(app.buttons["See your result"])
        // The number and the words under it are read out as one, so the score is not a plain text.
        expect(score(in: app))
        expect(app.staticTexts["Every round teaches you something new."])
        expect(app.images["Question 4: right"])
        try check(app, "Result")

        // The start screen remembers it.
        app.navigationBars.buttons.firstMatch.tap()
        expect(app.navigationBars["Sprout"])
        expect(score(in: app))
    }

    @MainActor
    func testPractice() throws {
        let app = try launch()
        tap(app.buttons["Practise"])
        tap(app.buttons["Easy"])
        tap(app.buttons["Geography"])
        try check(app, "Topics")
        tap(app.buttons["Practise 1 topic"])
        tap(app.buttons["Honshu (failing on purpose)"])
        expect(app.navigationBars["1 of 1 right"])
        try check(app, "Practice")
        tap(app.buttons["Back to start"])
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

    /// Keeps a screenshot, and fails if something has no label for VoiceOver.
    @MainActor
    private func check(_ app: XCUIApplication, _ name: String) throws {
        keepScreenshot(app.screenshot(), name)
        try app.performAccessibilityAudit(for: .sufficientElementDescription)
    }

    /// The name becomes the caption on the pull request.
    @MainActor
    private func keepScreenshot(_ screenshot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func tap(_ element: XCUIElement, line: UInt = #line) {
        expect(element, line: line)
        element.tap()
    }

    @MainActor
    private func expect(_ element: XCUIElement, line: UInt = #line) {
        // Waiting takes a second even for something that is already there, so look first.
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 10), "Not on the screen: \(element)", line: line)
    }

    @MainActor
    private func score(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "1 of 4 right")).firstMatch
    }

    @MainActor
    private func text(containing words: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }
}
