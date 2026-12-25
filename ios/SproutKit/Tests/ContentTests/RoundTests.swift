import Foundation
import Testing

@testable import Content

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let sample = try! Data(contentsOf: shared("sample-round.json"))

@Test func readsTheRoundTheServerSends() throws {
    let round = try #require(try ServerQuestionSource.round(from: sample, response: response(200)))
    #expect(round.day.rawValue == "2026-12-31")
    #expect(round.questions.count == 5)
    #expect(Set(round.questions.map(\.topic)).count >= 3)
}

@Test func hasNoRoundWhenTheServerHasNone() throws {
    #expect(try ServerQuestionSource.round(from: Data(), response: response(404)) == nil)
}

@Test func reportsServerErrors() {
    #expect(throws: ServerQuestionSource.UnexpectedStatus(code: 500)) {
        try ServerQuestionSource.round(from: sample, response: response(500))
    }
}

@Test func leavesOutQuestionTypesItDoesNotKnow() throws {
    let text = String(decoding: sample, as: UTF8.self)
    let first = try #require(text.range(of: "multiple_choice"))
    let newer = Data(text.replacingCharacters(in: first, with: "hologram").utf8)
    let round = try JSONDecoder().decode(Round.self, from: newer)
    #expect(round.questions.map(\.id) == ["round-2", "round-3", "round-4", "round-5"])
}

@Test func rejectsARoundWithNothingItCanRead() {
    let newer = String(decoding: sample, as: UTF8.self)
        .replacingOccurrences(of: "multiple_choice", with: "hologram")
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(Round.self, from: Data(newer.utf8))
    }
}

@Test func readsTheDaysThatHaveARound() throws {
    let data = try Data(contentsOf: shared("sample-round-days.json"))
    let days = try ServerQuestionSource.roundDays(from: data, response: response(200))
    #expect(days.map(\.rawValue) == ["2027-01-01", "2026-12-31"])
}

@Test func aDayCanBeTurnedIntoADateAndBack() throws {
    let day = Day(rawValue: "2026-12-31")
    #expect(Day(try #require(day.date())) == day)
    #expect(Day(rawValue: "someday").date() == nil)
}

@Test(arguments: [("Pacific/Kiritimati", "2027-01-01"), ("America/Los_Angeles", "2026-12-31")])
func theDayDependsOnWhereThePlayerIs(timeZone: String, day: String) throws {
    let date = try Date("2026-12-31T12:00:00Z", strategy: .iso8601)
    #expect(Day(date, in: try #require(TimeZone(identifier: timeZone))).rawValue == day)
}
