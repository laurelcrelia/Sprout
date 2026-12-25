import Content

/// Where the player's progress is kept. Screens use this, never a specific store.
public protocol ProgressStore: Sendable {
    /// `nil` if the player hasn't answered anything in that day's round.
    func record(for day: Day) throws -> RoundRecord?
    func save(_ record: RoundRecord) throws
}
