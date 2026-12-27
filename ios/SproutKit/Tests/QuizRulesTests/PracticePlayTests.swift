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

@Test func practiceNeverRepeatsASmallTopicPlayedToTheEnd() throws {
    var play = PracticePlay()
    var shown: [String] = []
    // The server keeps sending the same few questions, as a small topic would.
    for _ in 0..<5 {
        play.add(try questions("a", "b", "c"))
        while let question = play.current {
            shown.append(question.id)
            play.answerCurrent(correctly: true)
            play.moveOn()
        }
    }
    #expect(shown == ["a", "b", "c"])
    #expect(play.add(try questions("a", "b", "c")) == 0)
    #expect(play.current == nil)
}

@Test func practiceAsksTheServerToLeaveOutWhatItHas() throws {
    var play = PracticePlay()
    play.add(try questions("a", "b"))
    play.answerCurrent(correctly: true)
    play.moveOn()
    #expect(play.excludedIDs == ["a", "b"])
}

@Test func practiceKeepsWhatWasHadWhenTheChoiceChanges() throws {
    var play = PracticePlay()
    play.add(try questions("a", "b", "c"))
    play.answerCurrent(correctly: true)
    play.moveOn()
    // "b" is showing but not answered, and "c" has not been shown.
    play.changeChoice()
    #expect(play.current == nil)
    #expect(play.currentResult == nil)
    #expect(play.answeredCount == 1)
    play.add(try questions("a", "b", "c", "d"))
    #expect(play.current?.id == "c")
    #expect(play.excludedIDs == ["a", "b", "c", "d"])
    #expect(play.add(try questions("a", "b")) == 0)
}

@Test func practiceStartsOverWithANewPlay() throws {
    var play = PracticePlay()
    play.add(try questions("a"))
    play.answerCurrent(correctly: true)
    play.moveOn()
    play = PracticePlay()
    play.add(try questions("a"))
    #expect(play.current?.id == "a")
    #expect(play.answeredCount == 0)
}
