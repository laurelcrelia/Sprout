/// The player's overall score: daily rounds and practice together.
public struct ProfileSummary: Equatable, Sendable {
    /// Daily rounds with every question answered. Practice has no rounds.
    public let finishedRounds: Int
    /// Questions answered in daily rounds and practice.
    public let answered: Int
    public let correct: Int

    public var hasPlayed: Bool { answered > 0 }

    /// Each question counts once, by its first answer: replays and starting over change nothing,
    /// and a daily question that comes back in practice isn't counted again.
    public init(records: [RoundRecord], practice: [PracticeAnswer] = []) {
        finishedRounds = records.count(where: \.isFinished)
        let items = CountedAnswers.merge(records: records, practice: practice)
        answered = items.count
        correct = items.count(where: \.isCorrect)
    }
}
