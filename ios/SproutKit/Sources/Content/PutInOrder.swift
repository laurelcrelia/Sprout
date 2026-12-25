/// "Put these in order" question. `items` are listed in the right order.
public struct PutInOrder: Equatable, Sendable {
    public let items: [String]

    public var answer: String { items.joined(separator: " → ") }
}

extension PutInOrder: Decodable {
    private enum CodingKeys: CodingKey {
        case items
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = try container.decode([String].self, forKey: .items)
        guard items.count >= 2, Set(items).count == items.count else {
            throw DecodingError.dataCorruptedError(
                forKey: .items, in: container,
                debugDescription: "Needs at least two different items")
        }
    }
}
