import Content
import Foundation

/// What the player did in one day's round.
///
/// This is saved on the phone. Only add optional properties, so that older progress stays readable.
public struct RoundRecord: Codable, Equatable, Sendable {
    public struct Answer: Codable, Equatable, Sendable {
        public let questionID: String
        public let isCorrect: Bool
        public let answeredAt: Date
        /// `nil` for answers saved before topics were kept.
        public let topic: String?
    }

    public let day: Day
    public private(set) var questionCount: Int
    public private(set) var answers: [Answer] = []

    public init(day: Day, questionCount: Int) {
        self.day = day
        self.questionCount = questionCount
    }

    public var isFinished: Bool { answers.count >= questionCount }
    public var correctCount: Int { answers.count(where: \.isCorrect) }

    /// Whether each answered question was right, by question ID.
    public var results: [String: Bool] {
        Dictionary(answers.map { ($0.questionID, $0.isCorrect) }) { first, _ in first }
    }

    /// Follows the round if a question was removed from it, so the round can still be finished.
    public mutating func update(toQuestionIDs ids: [String]) {
        questionCount = ids.count
        answers.removeAll { !ids.contains($0.questionID) }
    }

    /// Only the first answer to a question counts.
    public mutating func add(questionID: String, isCorrect: Bool, topic: String? = nil, at date: Date = .now) {
        guard results[questionID] == nil else { return }
        answers.append(
            Answer(questionID: questionID, isCorrect: isCorrect, answeredAt: date, topic: topic))
    }
}
