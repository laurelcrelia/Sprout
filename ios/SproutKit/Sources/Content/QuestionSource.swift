/// Where questions come from. Screens use this, never a specific source.
public protocol QuestionSource: Sendable {
    func latestQuestion() async throws -> Question
}
