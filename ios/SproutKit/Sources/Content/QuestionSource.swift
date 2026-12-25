/// Where questions come from. Screens use this, never a specific source.
public protocol QuestionSource: Sendable {
    /// The round for a day, or the newest earlier one if that day's isn't ready.
    /// `nil` if there is no round at all yet.
    func round(for day: Day) async throws -> Round?

    /// A few random questions, for playing on after the round. Some may come back another time.
    func practiceQuestions() async throws -> [Question]
}
