import Content

/// Which questions from daily rounds can come back in practice.
public enum EarlierRoundQuestions {
    /// Days of rounds the player has finished, so practice never gives away a round they can still play.
    public static func finishedDays(in records: [RoundRecord]) -> [Day] {
        records.filter(\.isFinished).map(\.day).sorted(by: >)
    }

    /// The map, put-in-order and guess-the-number questions of a round that fit the choice.
    /// They have no level, so none are used for a single level.
    public static func practiceQuestions(
        from round: Round, topics: Set<String>, level: PracticeLevel
    ) -> [Question] {
        guard level == .mix else { return [] }
        let wanted = Set(topics.map { $0.lowercased() })
        return round.questions.filter { question in
            if case .multipleChoice = question.kind { return false }
            return wanted.isEmpty || wanted.contains(question.topic.lowercased())
        }
    }
}
