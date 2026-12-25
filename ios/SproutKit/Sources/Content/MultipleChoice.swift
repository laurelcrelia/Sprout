public struct MultipleChoice: Equatable, Sendable {
    public let choices: [String]
    public let answerIndex: Int

    public var answer: String { choices[answerIndex] }
}

extension MultipleChoice: Decodable {
    private enum CodingKeys: CodingKey {
        case choices, answerIndex
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        choices = try container.decode([String].self, forKey: .choices)
        answerIndex = try container.decode(Int.self, forKey: .answerIndex)
        guard choices.indices.contains(answerIndex) else {
            throw DecodingError.dataCorruptedError(
                forKey: .answerIndex, in: container,
                debugDescription: "The answer is not one of the choices")
        }
    }
}
