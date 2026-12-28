/// The player's overall score: daily rounds and practice together.
public struct ProfileSummary: Equatable, Sendable {
    /// Daily rounds with every question answered. Practice has no rounds.
    public let finishedRounds: Int
    /// Questions answered in daily rounds and practice.
    public let answered: Int
    public let correct: Int

    public var hasPlayed: Bool { answered > 0 }

    /// Each question counts once, by its latest answer, also when a daily round is played again
    /// or its question comes back in practice.
    /// `view` picks all questions, only those from daily rounds, or only ready-made practice ones.
    /// Practice has no rounds, so its `finishedRounds` is 0.
    public init(records: [RoundRecord], practice: [PracticeAnswer] = [], view: ProfileView = .all) {
        finishedRounds = view == .practice ? 0 : records.count(where: \.isFinished)
        let items = CountedAnswers.merge(records: records, practice: practice, view: view)
        answered = items.count
        correct = items.count(where: \.isCorrect)
    }
}
