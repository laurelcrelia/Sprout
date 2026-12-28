import Foundation

/// One answer given in practice. Saved on the phone, one per line, so saving never rewrites the others.
/// Only add optional properties, so that older progress stays readable.
public struct PracticeAnswer: Codable, Equatable, Sendable {
    public let questionID: String
    public let topic: String
    public let isCorrect: Bool
    public let answeredAt: Date

    public init(questionID: String, topic: String, isCorrect: Bool, answeredAt: Date = .now) {
        self.questionID = questionID
        self.topic = topic
        self.isCorrect = isCorrect
        self.answeredAt = answeredAt
    }
}

/// The answers that count in the profile: daily rounds and practice together.
enum CountedAnswers {
    struct Item {
        let topic: String?
        let isCorrect: Bool
    }

    /// Only the first answer to each question counts. A question answered in a daily round
    /// never counts again from practice, and a question practised twice counts once.
    static func merge(records: [RoundRecord], practice: [PracticeAnswer]) -> [Item] {
        var seen = Set<String>()
        var items: [Item] = []
        for answer in records.flatMap(\.answers) where seen.insert(answer.questionID).inserted {
            items.append(Item(topic: answer.topic, isCorrect: answer.isCorrect))
        }
        for answer in practice.sorted(by: { $0.answeredAt < $1.answeredAt })
        where seen.insert(answer.questionID).inserted {
            items.append(Item(topic: answer.topic, isCorrect: answer.isCorrect))
        }
        return items
    }

    /// Practice calls the database's "Science & Nature" "nature", and the daily round calls it
    /// "science and nature". The profile shows them as one topic. Only used for counting.
    static func profileTopic(_ topic: String) -> String {
        topic.lowercased() == "nature" ? "science and nature" : topic
    }
}
