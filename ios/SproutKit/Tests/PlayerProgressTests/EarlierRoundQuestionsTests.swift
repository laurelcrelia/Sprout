import Content
import Foundation
import Testing

@testable import PlayerProgress

private func question(_ id: String, topic: String, number: Bool) throws -> Question {
    let type = number ? "number_guess" : "multiple_choice"
    let content = number
        ? #"{"unit": "m", "answer": 10, "min": 0, "max": 100, "tolerance": 5, "step": 1}"#
        : #"{"choices": ["A", "B"], "answerIndex": 0}"#
    let json = """
        {"id": "\(id)", "type": "\(type)", "topic": "\(topic)", "prompt": "?", "content": \(content),
         "explanation": "Because.", "source": {"title": "S", "url": "https://sprout.test"}}
        """
    return try JSONDecoder().decode(Question.self, from: Data(json.utf8))
}

private let day = Day(rawValue: "2026-12-30")

@Test func onlyFinishedRoundsCanComeBack() {
    var finished = RoundRecord(day: Day(rawValue: "2026-12-28"), questionCount: 1)
    finished.add(questionID: "a", isCorrect: false)
    let half = RoundRecord(day: Day(rawValue: "2026-12-29"), questionCount: 2)
    #expect(EarlierRoundQuestions.finishedDays(in: [half, finished]) == [finished.day])
}

@Test func takesOnlyNonMultipleChoiceQuestions() throws {
    let round = Round(day: day, questions: [
        try question("a", topic: "history", number: false), try question("b", topic: "history", number: true),
    ])
    let found = EarlierRoundQuestions.practiceQuestions(from: round, topics: [], level: .mix)
    #expect(found.map(\.id) == ["b"])
}

@Test func followsTheChosenTopicsIgnoringCapitals() throws {
    let round = Round(day: day, questions: [
        try question("a", topic: "History", number: true), try question("b", topic: "geography", number: true),
    ])
    let found = EarlierRoundQuestions.practiceQuestions(from: round, topics: ["history"], level: .mix)
    #expect(found.map(\.id) == ["a"])
}

@Test func isLeftOutWhenALevelIsChosen() throws {
    let round = Round(day: day, questions: [try question("a", topic: "history", number: true)])
    #expect(EarlierRoundQuestions.practiceQuestions(from: round, topics: [], level: .easy).isEmpty)
}
