import Content

/// One player's way through a round. The current question stays until the player moves on.
public struct RoundPlay: Equatable, Sendable {
    public let round: Round
    /// Whether each answered question was right, by question ID.
    public private(set) var results: [String: Bool]
    private var index: Int

    /// Carries on at the first question without a result.
    public init(_ round: Round, results: [String: Bool] = [:]) {
        self.round = round
        self.results = results.filter { id, _ in round.questions.contains { $0.id == id } }
        index = 0
        skipAnswered()
    }

    /// `nil` once the round is finished.
    public var current: Question? {
        round.questions.indices.contains(index) ? round.questions[index] : nil
    }

    /// Counts from 1.
    public var position: Int { index + 1 }

    public var isCurrentAnswered: Bool {
        current.map { results[$0.id] != nil } ?? false
    }

    public var isLastQuestion: Bool {
        round.questions.allSatisfy { $0 == current || results[$0.id] != nil }
    }

    /// Only the first answer counts.
    public mutating func answerCurrent(correctly isCorrect: Bool) {
        guard let current, !isCurrentAnswered else { return }
        results[current.id] = isCorrect
    }

    /// Does nothing until the current question is answered.
    public mutating func moveOn() {
        guard isCurrentAnswered else { return }
        skipAnswered()
    }

    private mutating func skipAnswered() {
        while isCurrentAnswered { index += 1 }
    }
}
