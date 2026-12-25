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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        day = try container.decode(Day.self, forKey: .day)
        questions = try container.decodeReadableQuestions(forKey: .questions)
    }
}
