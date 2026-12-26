import Foundation

public struct Question: Identifiable, Equatable, Sendable {
    public let id: String
    public let topic: String
    public let prompt: String
    public let kind: Kind
    public let explanation: String
    public let source: Source

    /// One case for each question type.
    public enum Kind: Equatable, Sendable {
        case multipleChoice(MultipleChoice)
        case mapTap(MapTap)
        case putInOrder(PutInOrder)
        case numberGuess(NumberGuess)
    }

    /// The `type` of every kind of question this version can read. Add one here with each new `Kind`.
    public static let knownTypes = ["multiple_choice", "map_tap", "put_in_order", "number_guess"]

    /// The right answer in words, to show after a wrong one.
    public var answer: String {
        switch kind {
        case .multipleChoice(let content): content.answer
        case .mapTap(let content): content.answer
        case .putInOrder(let content): content.answer
        case .numberGuess(let content): content.answer
        }
    }

    /// Whether an answer can be right without being exact, so the player still needs to see the exact one.
    public var isRightWhenClose: Bool {
        if case .numberGuess = kind { true } else { false }
    }

    /// Whether the licence of Open Trivia Database asks for a credit with this question.
    public var isFromOpenTriviaDatabase: Bool { source.url.host() == "opentdb.com" }

    public struct Source: Decodable, Equatable, Sendable {
        public let title: String
        public let url: URL
    }
}

extension Question: Decodable {
    private enum CodingKeys: CodingKey {
        case id, type, topic, prompt, content, explanation, source
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        topic = try container.decode(String.self, forKey: .topic)
        prompt = try container.decode(String.self, forKey: .prompt)
        explanation = try container.decode(String.self, forKey: .explanation)
        source = try container.decode(Source.self, forKey: .source)

        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "multiple_choice":
            kind = .multipleChoice(try container.decode(MultipleChoice.self, forKey: .content))
        case "map_tap":
            kind = .mapTap(try container.decode(MapTap.self, forKey: .content))
        case "put_in_order":
            kind = .putInOrder(try container.decode(PutInOrder.self, forKey: .content))
        case "number_guess":
            kind = .numberGuess(try container.decode(NumberGuess.self, forKey: .content))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .type, in: container, debugDescription: "Unknown question type \(type)")
        }
    }
}
