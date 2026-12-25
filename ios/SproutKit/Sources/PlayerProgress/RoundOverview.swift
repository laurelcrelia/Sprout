import Content

/// Every round the player can open, with how far they got in it.
public struct RoundOverview: Equatable, Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let day: Day
        /// `nil` if the player hasn't started it.
        public let record: RoundRecord?

        public var id: Day { day }
    }

    /// `nil` if today's round isn't ready yet.
    public let today: Entry?
    /// Newest first.
    public let earlier: [Entry]

    /// Days the player has answered in are included even if the server's list is missing,
    /// so results can be seen without a connection.
    public init(days: [Day], records: [RoundRecord], today: Day) {
        let records = Dictionary(records.map { ($0.day, $0) }) { _, last in last }
        let entries = Set(days).union(records.keys)
            .sorted(by: >)
            .map { Entry(day: $0, record: records[$0]) }
        self.today = entries.first { $0.day == today }
        earlier = entries.filter { $0.day < today }
    }
}
