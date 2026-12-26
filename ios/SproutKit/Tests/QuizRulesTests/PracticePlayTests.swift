import Content
import Testing

@testable import QuizRules

@Test func practiceMovesThroughQuestionsAndCounts() throws {
    var play = PracticePlay()
    #expect(play.current == nil)
    play.add(try questions("a", "b"))
    play.answerCurrent(correctly: true)
    play.answerCurrent(correctly: false)
    #expect(play.current?.id == "a")
    play.moveOn()
    #expect(play.current?.id == "b")
    play.answerCurrent(correctly: false)
    #expect(play.answeredCount == 2)
    #expect(play.correctCount == 1)
}

@Test func practiceStaysOnAQuestionUntilItIsAnswered() throws {
    var play = PracticePlay()
    play.add(try questions("a", "b"))
    play.moveOn()
    #expect(play.current?.id == "a")
}

@Test func practiceAsksForMoreBeforeItRunsOut() throws {
    var play = PracticePlay()
    #expect(play.needsMore)
    play.add(try questions("a", "b", "c"))
    #expect(!play.needsMore)
    play.answerCurrent(correctly: true)
    play.moveOn()
    #expect(play.needsMore)
}

@Test func practiceLeavesOutQuestionsAlreadySeen() throws {
    var play = PracticePlay()
    play.add(try questions("a"))
    play.answerCurrent(correctly: true)
    play.moveOn()
    play.add(try questions("a", "b"))
    #expect(play.current?.id == "b")
}

@Test func practiceDoesNotRepeatAQuestionStraightAway() throws {
    var play = PracticePlay()
    play.add(try questions("a", "b"))
    for _ in 0..<2 {
        play.answerCurrent(correctly: true)
        play.moveOn()
    }
    play.add(try questions("b", "a"))
    #expect(play.current?.id == "a")
}

@Test func practiceRepeatsQuestionsWhenThereIsNothingElse() throws {
    var play = PracticePlay()
    play.add(try questions("a"))
    play.answerCurrent(correctly: true)
    play.moveOn()
    play.add(try questions("a"))
    #expect(play.current?.id == "a")
}
