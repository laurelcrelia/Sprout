/// The questions for one day.
public struct Round: Equatable, Sendable {
    public let day: Day
    public let questions: [Question]

    public init(day: Day, questions: [Question]) {
        self.day = day
        self.questions = questions
    }
}

extension Round: Decodable {
    private enum CodingKeys: CodingKey {
        case day, questions
    }

    /// An older app may not know a newer question type, so it leaves those questions out.
    private struct Readable: Decodable {
        let question: Question?

        init(from decoder: any Decoder) throws {
            question = try? Question(from: decoder)
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        day = try container.decode(Day.self, forKey: .day)
        questions = try container.decode([Readable].self, forKey: .questions).compactMap(\.question)
        guard !questions.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .questions, in: container,
                debugDescription: "None of the questions can be read")
        }
    }
}
