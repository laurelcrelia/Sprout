import Content
import Testing

@testable import QuizRules

private func round() throws -> Round {
    Round(day: Day(rawValue: "2026-12-31"), questions: try questions("a", "b", "c"))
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
