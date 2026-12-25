import Foundation
import Testing

@testable import Content

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The server's tests check that it sends exactly this file.
private let sample = try! Data(
    contentsOf: URL(filePath: #filePath).appending(path: "../../../../../shared/sample-question.json")
        .standardized)

private func response(_ code: Int) -> HTTPURLResponse {
    HTTPURLResponse(
        url: URL(string: "https://sprout.test")!, statusCode: code, httpVersion: nil,
        headerFields: nil)!
}

private func sampleReplacing(_ old: String, with new: String) -> Data {
    let text = String(decoding: sample, as: UTF8.self)
    precondition(text.contains(old))
    return Data(text.replacingOccurrences(of: old, with: new).utf8)
}

@Test func readsWhatTheServerSends() throws {
    let question = try ServerQuestionSource.question(from: sample, response: response(200))
    #expect(question.id == "sample-1")
    #expect(question.topic == "geography")
    #expect(question.source.url.host() == "whc.unesco.org")
    guard case .multipleChoice(let content) = question.kind else {
        Issue.record("Expected multiple choice")
        return
    }
    #expect(content.choices[content.answerIndex] == "Russia")
}

@Test func reportsServerErrors() {
    #expect(throws: ServerQuestionSource.UnexpectedStatus(code: 500)) {
        try ServerQuestionSource.question(from: sample, response: response(500))
    }
}

@Test func rejectsQuestionTypesItDoesNotKnow() {
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(
            Question.self, from: sampleReplacing("multiple_choice", with: "hologram"))
    }
}

@Test func rejectsAnAnswerThatIsNotAChoice() {
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(
            Question.self, from: sampleReplacing("\"answerIndex\": 2", with: "\"answerIndex\": 4"))
    }
}
