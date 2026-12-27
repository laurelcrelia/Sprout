import Content
import Foundation

/// One month of days up to and including today, laid out in weeks.
public struct RoundCalendar: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case finished
        case started
        case notPlayed
        case noRound
    }

    public struct Score: Equatable, Sendable {
        public let correct: Int
        public let total: Int
    }

    public struct Cell: Equatable, Sendable, Identifiable {
        public let day: Day
        public let number: Int
        /// `nil` for days after today, and for today if its round isn't ready yet.
        public let status: Status?
        public let isToday: Bool
        /// Correct answers and questions, only for finished days.
        public let score: Score?

        public var id: Day { day }
        /// Only days with a round can be opened.
        public var hasRound: Bool { status == .finished || status == .started || status == .notPlayed }
    }

    public let year: Int
    public let month: Int
    /// Each week has 7 places, Sunday first. `nil` is a place outside the month.
    public let weeks: [[Cell?]]

    /// The first of the month, for showing its name.
    public var firstDay: Day { Day(rawValue: Self.raw(year, month, 1)) }

    /// The months from the oldest day with a round to today's. Newest first.
    /// Empty if there are no days to show.
    public static func months(for overview: RoundOverview, today: Day) -> [RoundCalendar] {
        guard let oldest = (overview.earlier.last ?? overview.today)?.day, let start = parts(of: oldest),
            let end = parts(of: today)
        else { return [] }
        var result: [RoundCalendar] = []
        var (year, month) = (start.year, start.month)
        while (year, month) <= (end.year, end.month) {
            result.append(RoundCalendar(year: year, month: month, overview: overview, today: today))
            month += 1
            if month > 12 { (year, month) = (year + 1, 1) }
        }
        return result.reversed()
    }

    public init(year: Int, month: Int, overview: RoundOverview, today: Day) {
        self.year = year
        self.month = month
        let shown = overview.earlier + [overview.today].compactMap { $0 }
        let entries = Dictionary(shown.map { ($0.day, $0) }) { first, _ in first }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let first = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        let length = calendar.range(of: .day, in: .month, for: first)!.count
        let offset = calendar.component(.weekday, from: first) - 1

        var places: [Cell?] = Array(repeating: nil, count: offset)
        for number in 1...length {
            let day = Day(rawValue: Self.raw(year, month, number))
            let status: Status?
            if day < today {
                status = Self.status(of: entries[day])
            } else if day == today {
                status = entries[day].map { Self.status(of: $0) }
            } else {
                status = nil
            }
            var score: Score?
            if status == .finished, let record = entries[day]?.record {
                score = Score(correct: record.correctCount, total: record.questionCount)
            }
            places.append(
                Cell(day: day, number: number, status: status, isToday: day == today, score: score))
        }
        while places.count % 7 != 0 { places.append(nil) }
        weeks = stride(from: 0, to: places.count, by: 7).map { Array(places[$0..<$0 + 7]) }
    }

    private static func status(of entry: RoundOverview.Entry?) -> Status {
        guard let entry else { return .noRound }
        guard let record = entry.record else { return .notPlayed }
        return record.isFinished ? .finished : .started
    }

    private static func raw(_ year: Int, _ month: Int, _ day: Int) -> String {
        func padded(_ number: Int, _ length: Int) -> String {
            let digits = String(number)
            return String(repeating: "0", count: max(0, length - digits.count)) + digits
        }
        return "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))"
    }

    private static func parts(of day: Day) -> (year: Int, month: Int)? {
        let parts = day.rawValue.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return (parts[0], parts[1])
    }
}
