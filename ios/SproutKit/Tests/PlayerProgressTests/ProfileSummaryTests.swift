import Content
import Testing

@testable import PlayerProgress

struct ProfileSummaryTests {
    private func record(_ day: String, count: Int, answers: [Bool]) -> RoundRecord {
        var r = RoundRecord(day: Day(rawValue: day), questionCount: count)
        for (i, ok) in answers.enumerated() { r.add(questionID: "\(day)-\(i)", isCorrect: ok) }
        return r
    }

    @Test func startsEmpty() {
        let s = ProfileSummary(records: [])
        #expect(s.finishedRounds == 0 && s.correct == 0 && !s.hasPlayed)
    }

    @Test func countsFinishedRoundsAndRightAnswers() {
        let s = ProfileSummary(records: [
            record("2026-01-01", count: 2, answers: [true, false]),
            record("2026-01-02", count: 3, answers: [true]),
        ])
        #expect(s.finishedRounds == 1)
        #expect(s.answered == 3)
        #expect(s.correct == 2)
        #expect(s.hasPlayed)
    }

    @Test func replaysDoNotCount() {
        var r = record("2026-01-01", count: 1, answers: [false])
        r.add(questionID: "2026-01-01-0", isCorrect: true)
        #expect(ProfileSummary(records: [r]).correct == 0)
    }
}
