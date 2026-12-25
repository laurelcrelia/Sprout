/// A player's report that a question has a problem. The server keeps them for Laurel to look at.
public struct QuestionReport: Codable, Equatable, Sendable {
    public enum Reason: String, Codable, CaseIterable, Sendable {
        case wrong
        case unclear
    }

    public let questionId: String
    public let reason: Reason

    public init(questionId: String, reason: Reason) {
        self.questionId = questionId
        self.reason = reason
    }
}
