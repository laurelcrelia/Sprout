import Foundation

/// Puts together what the app gets in a test, from the examples in `shared` of what the server sends.
enum SampleQuestions {
    /// A round for today with a number question and a map question between two others, and one practice question.
    static func forToday() throws -> String {
        let round = try read("sample-round.json")
        guard let questions = round["questions"] as? [Any], questions.count > 1 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let today = Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        let everything: [String: Any] = [
            "round": [
                "day": today,
                "questions": [questions[0], try read("sample-number-question.json"), try read("sample-map-question.json"), questions[1]],
            ],
            "topics": try read("sample-practice-topics.json")["topics"] ?? [],
            "practice": try read("sample-practice.json")["questions"] ?? [],
        ]
        return String(decoding: try JSONSerialization.data(withJSONObject: everything), as: UTF8.self)
    }

    private static func read(_ name: String) throws -> [String: Any] {
        let file = URL(filePath: #filePath).appending(path: "../../../shared/\(name)").standardized
        let content = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
        guard let content = content as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
        return content
    }
}
