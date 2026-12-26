import Content
import Foundation
import Testing

@testable import PlayerProgress

struct TopicSummaryTests {
    private func record(_ answers: [(String, Bool, String?)]) -> RoundRecord {
        var r = RoundRecord(day: Day(rawValue: "2026-01-01"), questionCount: answers.count)
        for a in answers { r.add(questionID: a.0, isCorrect: a.1, topic: a.2) }
        return r
    }

    @Test func countsAnswersAndRightPerTopic() {
        let s = TopicSummary(records: [
            record([("a", true, "History"), ("b", false, "History"), ("c", true, "Geography")])
        ])
        #expect(s.topics.map(\.topic) == ["History", "Geography"])
        #expect(s.topics[0].answered == 2)
        #expect(s.topics[0].correct == 1)
    }

    @Test func replaysDoNotCount() {
        var r = record([("a", false, "History")])
        r.add(questionID: "a", isCorrect: true, topic: "History")
        let s = TopicSummary(records: [r])
        #expect(s.topics[0].answered == 1)
        #expect(s.topics[0].correct == 0)
    }

    @Test func fewAnswersAreTooEarlyToTell() {
        let few = TopicSummary(records: [record([("a", true, "Art")])])
        #expect(few.topics[0].isTooEarlyToTell)
        let many = TopicSummary(records: [record((0..<5).map { ("q\($0)", true, "Art") })])
        #expect(!many.topics[0].isTooEarlyToTell)
    }

    @Test func oldAnswersWithoutTopicAreCountedApart() {
        let s = TopicSummary(records: [record([("a", true, nil)])])
        #expect(s.topics.isEmpty)
        #expect(s.unknownTopicCount == 1)
    }

    @Test func progressSavedBeforeTopicsStillReads() throws {
        let json = """
            {"day":"2026-01-01","questionCount":1,"answers":[{"questionID":"a","isCorrect":true,"answeredAt":0}]}
            """
        let r = try JSONDecoder().decode(RoundRecord.self, from: Data(json.utf8))
        #expect(r.answers[0].topic == nil)
    }
}
