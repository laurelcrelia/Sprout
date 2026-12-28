/// How the player does in each topic, in daily rounds and practice together.
public struct TopicSummary: Equatable, Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let topic: String
        public let answered: Int
        public let correct: Int

        public var id: String { topic }
        /// With only a few answers, a score says little.
        public var isTooEarlyToTell: Bool { answered < TopicSummary.minimumAnswers }
    }

    /// Answers needed in a topic before its score means something.
    public static let minimumAnswers = 5

    /// Most answered first, then by name.
    public let topics: [Entry]
    /// Answers saved before topics were kept. They are left out of `topics`.
    public let unknownTopicCount: Int

    /// Each question counts once, by its latest answer, whether it was in a daily round or practice.
    public init(records: [RoundRecord], practice: [PracticeAnswer] = [], view: ProfileView = .all) {
        var counts: [String: (answered: Int, correct: Int)] = [:]
        var unknown = 0
        for answer in CountedAnswers.merge(records: records, practice: practice, view: view) {
            guard let name = answer.topic else {
                unknown += 1
                continue
            }
            let topic = CountedAnswers.profileTopic(name)
            counts[topic, default: (0, 0)].answered += 1
            if answer.isCorrect { counts[topic, default: (0, 0)].correct += 1 }
        }
        topics = counts
            .map { Entry(topic: $0.key, answered: $0.value.answered, correct: $0.value.correct) }
            .sorted { $0.answered != $1.answered ? $0.answered > $1.answered : $0.topic < $1.topic }
        unknownTopicCount = unknown
    }
}
