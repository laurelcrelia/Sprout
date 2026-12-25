import Content
import Foundation
import Testing

@testable import QuizRules

private func round() throws -> Round {
    let questions = ["a", "b", "c"].map { id in
        """
        {"id": "\(id)", "type": "multiple_choice", "topic": "history", "prompt": "?",
         "content": {"choices": ["A", "B"], "answerIndex": 0}, "explanation": "",
         "source": {"title": "", "url": "https://sprout.test"}}
        """
    }
    let json = #"{"day": "2026-12-31", "questions": [\#(questions.joined(separator: ","))]}"#
    return try JSONDecoder().decode(Round.self, from: Data(json.utf8))
}

@Test func goesThroughEveryQuestion() throws {
    var play = RoundPlay(try round())
    var seen: [String] = []
    while let question = play.current {
        seen.append("\(play.position)\(question.id)")
        play.answerCurrent(correctly: true)
        play.moveOn()
    }
    #expect(seen == ["1a", "2b", "3c"])
    #expect(play.results.count == 3)
}

@Test func staysOnAQuestionUntilItIsAnswered() throws {
    var play = RoundPlay(try round())
    play.moveOn()
    #expect(play.current?.id == "a")
}

@Test func staysOnAnAnsweredQuestionUntilThePlayerMovesOn() throws {
    var play = RoundPlay(try round())
    play.answerCurrent(correctly: false)
    #expect(play.current?.id == "a")
    #expect(play.isCurrentAnswered)
}

@Test func aSecondAnswerToAQuestionDoesNotCount() throws {
    var play = RoundPlay(try round())
    play.answerCurrent(correctly: false)
    play.answerCurrent(correctly: true)
    #expect(play.results == ["a": false])
}

@Test func carriesOnWhereThePlayerStopped() throws {
    let play = RoundPlay(try round(), results: ["a": true, "b": false, "gone": true])
    #expect(play.current?.id == "c")
    #expect(play.position == 3)
    #expect(play.isLastQuestion)
    #expect(play.results == ["a": true, "b": false])
}

@Test func hasNoQuestionLeftWhenAllAreAnswered() throws {
    let play = RoundPlay(try round(), results: ["a": true, "b": false, "c": true])
    #expect(play.current == nil)
}
