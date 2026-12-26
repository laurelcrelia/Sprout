/// The player's overall score in the daily rounds.
public struct ProfileSummary: Equatable, Sendable {
    /// Daily rounds with every question answered.
    public let finishedRounds: Int
    public let answered: Int
    public let correct: Int

    public var hasPlayed: Bool { answered > 0 }

    /// Records hold each question's first answer only, so replays and practice never count.
    public init(records: [RoundRecord]) {
        finishedRounds = records.count(where: \.isFinished)
        answered = records.reduce(0) { $0 + $1.answers.count }
        correct = records.reduce(0) { $0 + $1.correctCount }
    }
}
