/// Where questions come from. Screens use this, never a specific source.
public protocol QuestionSource: Sendable {
    /// The days that have a round, up to and including the given day.
    func roundDays(through day: Day) async throws -> [Day]

    /// The round for a day, or the newest earlier one if that day's isn't ready.
    /// `nil` if there is no round at all yet.
    func round(for day: Day) async throws -> Round?

    /// The topics that have practice questions.
    func practiceTopics() async throws -> [String]

    /// A few random questions, for playing on after the round, leaving out the ones with the given ids.
    /// Only from the given topics, or from all of them if there are none, and only of the given level.
    /// Fewer than usual, or none, when there are not enough of that kind.
    func practiceQuestions(topics: Set<String>, level: PracticeLevel, excluding: Set<String>) async throws -> [Question]

    /// Tells the server a question is wrong or unclear. Throws if it didn't get there.
    func send(_ report: QuestionReport) async throws
}
