import Foundation

/// "Guess the number" question, such as a year or a height. Close enough counts as right.
public struct NumberGuess: Equatable, Sendable {
    /// What the number counts, such as "metres". `"year"` is shown as a year, with BC for negatives.
    public let unit: String?
    public let value: Int
    /// The ends of the slider.
    public let min: Int
    public let max: Int
    /// How far off a guess may be and still be right.
    public let tolerance: Int
    /// How far one notch of the slider moves the guess.
    public let step: Int

    public var answer: String { format(value) }

    /// A distance between two numbers, such as "50 years" or "120 metres".
    public func formatGap(_ gap: Int) -> String {
        // The unit is a plural, so "1 metres" would be wrong.
        if unit == "year" { return gap == 1 ? "1 year" : "\(gap) years" }
        return gap == 1 ? "1" : format(gap)
    }

    /// The number as the player reads it, such as "8,849 metres" or "44 BC".
    public func format(_ number: Int) -> String {
        let text = formatWithoutUnit(number)
        guard let unit, unit != "year" else { return text }
        return "\(text) \(unit)"
    }

    /// Such as "8,849" or "44 BC", for where there is little room.
    public func formatWithoutUnit(_ number: Int) -> String {
        if unit == "year" { return number < 0 ? "\(-number) BC" : "\(number)" }
        return number.formatted(.number.locale(Locale(identifier: "en_US")))
    }
}

extension NumberGuess: Decodable {
    private enum CodingKeys: CodingKey {
        case unit, answer, min, max, tolerance, step
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        unit = try container.decodeIfPresent(String.self, forKey: .unit)
        value = try container.decode(Int.self, forKey: .answer)
        min = try container.decode(Int.self, forKey: .min)
        max = try container.decode(Int.self, forKey: .max)
        tolerance = try container.decode(Int.self, forKey: .tolerance)
        step = try container.decode(Int.self, forKey: .step)
        guard min < max, (min...max).contains(value) else {
            throw DecodingError.dataCorruptedError(
                forKey: .answer, in: container, debugDescription: "The answer must be on the slider")
        }
        guard tolerance > 0, step > 0, step <= max - min else {
            throw DecodingError.dataCorruptedError(
                forKey: .tolerance, in: container,
                debugDescription: "Tolerance and step must be positive")
        }
    }
}
