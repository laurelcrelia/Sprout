import Foundation
import Testing

@testable import Content

private let sample = try! Data(contentsOf: shared("sample-question.json"))

private func sampleReplacing(_ old: String, with new: String) -> Data {
    let text = String(decoding: sample, as: UTF8.self)
    precondition(text.contains(old))
    return Data(text.replacingOccurrences(of: old, with: new).utf8)
}

@Test func readsWhatTheServerSends() throws {
    let question = try JSONDecoder().decode(Question.self, from: sample)
    #expect(question.id == "sample-1")
    #expect(question.topic == "geography")
    #expect(question.source.url.host() == "whc.unesco.org")
    guard case .multipleChoice(let content) = question.kind else {
        Issue.record("Expected multiple choice")
        return
    }
    #expect(content.choices.count == 4)
    #expect(question.answer == "Russia")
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

@Test func onlyOpenTriviaDatabaseQuestionsNeedItsCredit() throws {
    #expect(!(try JSONDecoder().decode(Question.self, from: sample)).isFromOpenTriviaDatabase)
    let borrowed = sampleReplacing("https://whc.unesco.org/en/list/754", with: "https://opentdb.com")
    #expect(try JSONDecoder().decode(Question.self, from: borrowed).isFromOpenTriviaDatabase)
}
