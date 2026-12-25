import Content
import Testing

@testable import PlayerProgress

private let days = ["2026-12-29", "2026-12-30", "2026-12-31"].map(Day.init(rawValue:))
private let today = days[2]

@Test func separatesTodayFromEarlierDaysNewestFirst() {
    let overview = RoundOverview(days: days, records: [], today: today)
    #expect(overview.today?.day == today)
    #expect(overview.earlier.map(\.day) == [days[1], days[0]])
}

@Test func showsHowFarThePlayerGot() {
    var record = RoundRecord(day: days[0], questionCount: 5)
    record.add(questionID: "a", isCorrect: true)
    let overview = RoundOverview(days: days, records: [record], today: today)
    #expect(overview.earlier.map(\.record) == [nil, record])
}

@Test func hasNoRoundForTodayUntilItIsReady() {
    let overview = RoundOverview(days: [days[0]], records: [], today: today)
    #expect(overview.today == nil)
    #expect(overview.earlier.count == 1)
}

@Test func keepsPlayedDaysWhenTheServerCannotBeReached() {
    let record = RoundRecord(day: days[1], questionCount: 5)
    let overview = RoundOverview(days: [], records: [record], today: today)
    #expect(overview.earlier.map(\.day) == [days[1]])
}

/// After flying west it can be yesterday again.
@Test func leavesOutDaysAfterToday() {
    let record = RoundRecord(day: days[2], questionCount: 5)
    let overview = RoundOverview(days: [days[0]], records: [record], today: days[1])
    #expect(overview.today == nil)
    #expect(overview.earlier.map(\.day) == [days[0]])
}
