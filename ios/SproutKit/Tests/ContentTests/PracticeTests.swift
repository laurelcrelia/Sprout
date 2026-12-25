import Foundation
import Testing

@testable import Content

private let sample = try! Data(contentsOf: shared("sample-practice.json"))

@Test func readsThePracticeQuestionsTheServerSends() throws {
    let questions = try ServerQuestionSource.practiceQuestions(from: sample, response: response(200))
    #expect(questions.map(\.id) == ["practice-1"])
    #expect(questions.first?.source.title == "Open Trivia Database")
}

@Test func reportsWhenThereAreNoPracticeQuestions() {
    #expect(throws: ServerQuestionSource.UnexpectedStatus(code: 404)) {
        try ServerQuestionSource.practiceQuestions(from: Data(), response: response(404))
    }
}
