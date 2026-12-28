import Foundation

/// One answer given in practice or when playing a daily round again. Saved on the phone, one per line, so saving never rewrites the others.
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

/// Which questions the profile counts. A question belongs to Daily or Practice by its kind, not by
/// where it was answered: ready-made practice questions have an ID starting with `practice-`, and
/// every other question comes from a daily round. So no question is counted in both.
public enum ProfileView: String, CaseIterable, Identifiable, Sendable {
    case all, daily, practice

    public var id: String { rawValue }

    func includes(questionID: String) -> Bool {
        switch self {
        case .all: true
        case .daily: !questionID.hasPrefix("practice-")
        case .practice: questionID.hasPrefix("practice-")
        }
    }
}

/// The answers that count in the profile.
enum CountedAnswers {
    struct Item {
        let topic: String?
        let isCorrect: Bool
    }

    /// Each question counts once, by its latest answer, wherever it was given. So playing again
    /// can raise the score, and getting a question wrong later lowers it.
    static func merge(records: [RoundRecord], practice: [PracticeAnswer], view: ProfileView = .all) -> [Item] {
        var latest: [String: (item: Item, answeredAt: Date)] = [:]
        func count(_ id: String, _ item: Item, at date: Date) {
            guard view.includes(questionID: id) else { return }
            if let known = latest[id], known.answeredAt > date { return }
            latest[id] = (item, date)
        }
        for answer in records.flatMap(\.answers) {
            count(answer.questionID, Item(topic: answer.topic, isCorrect: answer.isCorrect), at: answer.answeredAt)
        }
        for answer in practice {
            count(answer.questionID, Item(topic: answer.topic, isCorrect: answer.isCorrect), at: answer.answeredAt)
        }
        return latest.values.map(\.item)
    }

    /// Practice calls the database's "Science & Nature" "nature", and the daily round calls it
    /// "science and nature". The profile shows them as one topic. Only used for counting.
    static func profileTopic(_ topic: String) -> String {
        topic.lowercased() == "nature" ? "science and nature" : topic
    }
}
