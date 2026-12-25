import Foundation

/// A calendar day where the player is, written like "2026-12-31".
public struct Day: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Noon on this day, for showing it. `nil` if it isn't a real day.
    public func date(in timeZone: TimeZone = .current) -> Date? {
        let parts = rawValue.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(
            from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    public init(_ date: Date, in timeZone: TimeZone = .current) {
        // Not the phone's own calendar, which can count years differently.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func padded(_ number: Int, to length: Int) -> String {
            let digits = String(number)
            return String(repeating: "0", count: max(0, length - digits.count)) + digits
        }
        rawValue = [padded(parts.year!, to: 4), padded(parts.month!, to: 2), padded(parts.day!, to: 2)]
            .joined(separator: "-")
    }
}

extension Day: Comparable {
    public static func < (first: Day, second: Day) -> Bool {
        first.rawValue < second.rawValue
    }
}
