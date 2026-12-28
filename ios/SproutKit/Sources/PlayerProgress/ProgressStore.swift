import Content

/// Where the player's progress is kept. Screens use this, never a specific store.
public protocol ProgressStore: Sendable {
    /// `nil` if the player hasn't answered anything in that day's round.
    func record(for day: Day) throws -> RoundRecord?
    /// Every day the player has answered something in.
    func records() throws -> [RoundRecord]
    func save(_ record: RoundRecord) throws
    /// Every answer given in practice and when playing a daily round again, oldest first.
    func practiceAnswers() throws -> [PracticeAnswer]
    func save(_ answer: PracticeAnswer) throws
}
