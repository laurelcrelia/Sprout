import Content
import Testing

@testable import PlayerProgress

private func day(_ raw: String) -> Day { Day(rawValue: raw) }
private let today = day("2026-12-10")

private func overview(days: [String], records: [RoundRecord] = []) -> RoundOverview {
    RoundOverview(days: days.map(day), records: records, today: today)
}

@Test func laysOutDecember2026StartingOnTuesday() {
    let calendar = RoundCalendar(year: 2026, month: 12, overview: overview(days: []), today: today)
    let first = calendar.weeks[0]
    #expect(first[0] == nil && first[1] == nil)
    #expect(first[2]?.number == 1)
    #expect(calendar.weeks.allSatisfy { $0.count == 7 })
    #expect(calendar.weeks.flatMap { $0 }.compactMap { $0 }.count == 31)
}

@Test func showsEachKindOfDay() {
    var started = RoundRecord(day: day("2026-12-02"), questionCount: 2)
    started.add(questionID: "a", isCorrect: true)
    var finished = RoundRecord(day: day("2026-12-03"), questionCount: 1)
    finished.add(questionID: "a", isCorrect: true)
    let o = overview(
        days: ["2026-12-02", "2026-12-03", "2026-12-04"], records: [started, finished])
    let cells = RoundCalendar(year: 2026, month: 12, overview: o, today: today)
        .weeks.flatMap { $0 }.compactMap { $0 }
    func status(_ n: Int) -> RoundCalendar.Status? { cells[n - 1].status }
    #expect(status(1) == .noRound)
    #expect(status(2) == .started)
    #expect(status(3) == .finished)
    #expect(status(4) == .notPlayed)
    #expect(status(11) == nil)
}

@Test func onlyFinishedDaysHaveAScore() {
    var started = RoundRecord(day: day("2026-12-02"), questionCount: 2)
    started.add(questionID: "a", isCorrect: true)
    var finished = RoundRecord(day: day("2026-12-03"), questionCount: 2)
    finished.add(questionID: "a", isCorrect: true)
    finished.add(questionID: "b", isCorrect: false)
    let o = overview(
        days: ["2026-12-02", "2026-12-03", "2026-12-04"], records: [started, finished])
    let cells = RoundCalendar(year: 2026, month: 12, overview: o, today: today)
        .weeks.flatMap { $0 }.compactMap { $0 }
    #expect(cells[2].score == RoundCalendar.Score(correct: 1, total: 2))
    #expect(cells[1].score == nil && cells[3].score == nil && cells[0].score == nil)
}

@Test func showsTodayWithItsStatusAndMarksIt() {
    var started = RoundRecord(day: today, questionCount: 2)
    started.add(questionID: "a", isCorrect: true)
    func cells(_ o: RoundOverview) -> [RoundCalendar.Cell] {
        RoundCalendar(year: 2026, month: 12, overview: o, today: today)
            .weeks.flatMap { $0 }.compactMap { $0 }
    }
    let notPlayed = cells(overview(days: ["2026-12-10"]))
    #expect(notPlayed[9].status == .notPlayed && notPlayed[9].isToday && notPlayed[9].hasRound)
    #expect(notPlayed.filter(\.isToday).count == 1)
    #expect(cells(overview(days: ["2026-12-10"], records: [started]))[9].status == .started)
}

@Test func leavesTodayEmptyWhenItsRoundIsNotReady() {
    let cells = RoundCalendar(
        year: 2026, month: 12, overview: overview(days: ["2026-12-02"]), today: today
    ).weeks.flatMap { $0 }.compactMap { $0 }
    #expect(cells[9].status == nil && !cells[9].hasRound)
}

@Test func showsTodaysMonthWhenOnlyTodayHasARound() {
    let months = RoundCalendar.months(for: overview(days: ["2026-12-10"]), today: today)
    #expect(months.map(\.month) == [12])
}

@Test func listsMonthsNewestFirstWithoutGaps() {
    let o = overview(days: ["2026-10-05"])
    let months = RoundCalendar.months(for: o, today: today)
    #expect(months.map(\.month) == [12, 11, 10])
}

@Test func hasNoMonthsWithoutEarlierDays() {
    #expect(RoundCalendar.months(for: overview(days: []), today: today).isEmpty)
}
