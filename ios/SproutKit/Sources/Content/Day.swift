import Foundation

/// A calendar day where the player is, written like "2026-12-31".
public struct Day: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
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
