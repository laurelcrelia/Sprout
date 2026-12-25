import XCTest

/// Takes the pictures that GitHub shows on each pull request.
///
/// The app gets `shared/sample-question.json` as its question. To add a screen, go to it here and
/// call `save`. The pictures appear in the order of their names, and a name becomes the caption.
final class ScreenshotTests: XCTestCase {
    @MainActor
    func testQuestion() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let answer = app.buttons["Russia"]
        XCTAssertTrue(answer.waitForExistence(timeout: 30))
        try save("1-question")

        answer.tap()
        XCTAssertTrue(app.staticTexts["That's right!"].waitForExistence(timeout: 10))
        try save("2-right-answer")
    }

    /// Saves only when `.github/workflows/app.yml` says where, so running this in Xcode leaves no files.
    @MainActor
    private func save(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOTS"] else { return }
        let file = URL(filePath: folder).appending(path: "\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
    }
}
