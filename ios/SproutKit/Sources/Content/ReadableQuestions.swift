/// An older app may not know a newer question type, so it leaves those questions out.
private struct Readable: Decodable {
    let question: Question?

    init(from decoder: any Decoder) throws {
        question = try? Question(from: decoder)
    }
}

extension KeyedDecodingContainer {
    /// Fails only if none of the questions can be read.
    func decodeReadableQuestions(forKey key: Key) throws -> [Question] {
        let questions = try decode([Readable].self, forKey: key).compactMap(\.question)
        guard !questions.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: "None of the questions can be read")
        }
        return questions
    }
}
