import Content
import Foundation
import Testing

@testable import QuizRules

private func attempt() throws -> MultipleChoiceAttempt {
    let json = Data(#"{"choices": ["A", "B", "C"], "answerIndex": 1}"#.utf8)
    return MultipleChoiceAttempt(try JSONDecoder().decode(MultipleChoice.self, from: json))
}

@Test func hasNoResultBeforeAnswering() throws {
    #expect(try attempt().isCorrect == nil)
}

@Test(arguments: [(0, false), (1, true), (2, false)])
func checksTheAnswer(choice: Int, correct: Bool) throws {
    var attempt = try attempt()
    attempt.choose(choice)
    #expect(attempt.isCorrect == correct)
}

@Test func onlyTheFirstChoiceCounts() throws {
    var attempt = try attempt()
    attempt.choose(0)
    attempt.choose(1)
    #expect(attempt.chosenIndex == 0)
}

@Test func ignoresChoicesThatDoNotExist() throws {
    var attempt = try attempt()
    attempt.choose(3)
    #expect(attempt.isCorrect == nil)
}
