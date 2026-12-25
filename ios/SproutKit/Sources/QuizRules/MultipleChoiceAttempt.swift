import Content

/// One player's go at a multiple-choice question. Only the first choice counts.
public struct MultipleChoiceAttempt: Equatable, Sendable {
    public let question: MultipleChoice
    public private(set) var chosenIndex: Int?

    public init(_ question: MultipleChoice) {
        self.question = question
    }

    /// `nil` until the player has answered.
    public var isCorrect: Bool? {
        chosenIndex.map { $0 == question.answerIndex }
    }

    public mutating func choose(_ index: Int) {
        guard chosenIndex == nil, question.choices.indices.contains(index) else { return }
        chosenIndex = index
    }
}
