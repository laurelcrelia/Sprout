import Content

/// One player's go at a put-in-order question. The player moves items, then checks once.
public struct PutInOrderAttempt: Equatable, Sendable {
    public let question: PutInOrder
    public private(set) var order: [String]
    public private(set) var isChecked = false

    /// `startOrder` must hold the same items as the question. If it doesn't, or if it is
    /// already right, the items start in reverse so the player always has something to do.
    public init(_ question: PutInOrder, startOrder: [String]) {
        self.question = question
        if startOrder.sorted() == question.items.sorted(), startOrder != question.items {
            order = startOrder
        } else {
            order = question.items.reversed()
        }
    }

    /// `nil` until the player has checked.
    public var isCorrect: Bool? {
        isChecked ? order == question.items : nil
    }

    public mutating func move(from source: Int, to destination: Int) {
        guard !isChecked, order.indices.contains(source), order.indices.contains(destination)
        else { return }
        order.insert(order.remove(at: source), at: destination)
    }

    public mutating func check() {
        isChecked = true
    }
}
