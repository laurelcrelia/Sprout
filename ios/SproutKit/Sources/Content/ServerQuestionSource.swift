import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Gets questions from the Sprout server.
public struct ServerQuestionSource: QuestionSource {
    public struct UnexpectedStatus: Error, Equatable {
        public let code: Int
    }

    private let server: URL
    private let session: URLSession

    public init(server: URL) {
        self.server = server
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)
    }

    public func roundDays(through day: Day) async throws -> [Day] {
        let address = server.appending(path: "v1/rounds")
            .appending(queryItems: [URLQueryItem(name: "through", value: day.rawValue)])
        let (data, response) = try await session.data(from: address)
        return try Self.roundDays(from: data, response: response)
    }

    public func round(for day: Day) async throws -> Round? {
        // Tells the server which question types this version can show, so it never sends one it can't.
        let address = server.appending(path: "v1/rounds/\(day.rawValue)")
            .appending(queryItems: [URLQueryItem(name: "types", value: Question.knownTypes.joined(separator: ","))])
        let (data, response) = try await session.data(from: address)
        return try Self.round(from: data, response: response)
    }

    public func practiceTopics() async throws -> [String] {
        let (data, response) = try await session.data(from: server.appending(path: "v1/practice/topics"))
        return try Self.practiceTopics(from: data, response: response)
    }

    public func practiceQuestions(
        topics: Set<String>, level: PracticeLevel, excluding: Set<String>
    ) async throws -> [Question] {
        // Tells the server which question types this version can show, so it never sends one it can't.
        var address = server.appending(path: "v1/practice")
            .appending(queryItems: [URLQueryItem(name: "types", value: Question.knownTypes.joined(separator: ","))])
        if !topics.isEmpty {
            address = address.appending(queryItems: [
                URLQueryItem(name: "topics", value: topics.sorted().joined(separator: ","))
            ])
        }
        if let name = level.serverName {
            address = address.appending(queryItems: [URLQueryItem(name: "level", value: name)])
        }
        // Only Sprout's own practice questions have a number on the server. Others are left out.
        let practiceIDs = excluding.filter { $0.hasPrefix("practice-") }
        if !practiceIDs.isEmpty {
            address = address.appending(queryItems: [
                URLQueryItem(name: "exclude", value: practiceIDs.sorted().joined(separator: ","))
            ])
        }
        let (data, response) = try await session.data(from: address)
        return try Self.practiceQuestions(from: data, response: response)
    }

    public func send(_ report: QuestionReport) async throws {
        let (_, response) = try await session.data(for: Self.request(for: report, server: server))
        let code = Self.status(of: response)
        guard code == 201 else { throw UnexpectedStatus(code: code) }
    }

    static func request(for report: QuestionReport, server: URL) throws -> URLRequest {
        var request = URLRequest(url: server.appending(path: "v1/reports"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(report)
        return request
    }

    static func roundDays(from data: Data, response: URLResponse) throws -> [Day] {
        try decode(RoundDays.self, from: data, response: response).days
    }

    static func round(from data: Data, response: URLResponse) throws -> Round? {
        if status(of: response) == 404 { return nil }
        return try decode(Round.self, from: data, response: response)
    }

    static func practiceQuestions(from data: Data, response: URLResponse) throws -> [Question] {
        // Nothing matches the choice of topics and level.
        if status(of: response) == 404 { return [] }
        return try decode(PracticeQuestions.self, from: data, response: response).questions
    }

    static func practiceTopics(from data: Data, response: URLResponse) throws -> [String] {
        // A server from before topics could be chosen.
        if status(of: response) == 404 { return [] }
        return try decode(PracticeTopics.self, from: data, response: response).topics
    }

    private static func decode<Value: Decodable>(
        _ type: Value.Type, from data: Data, response: URLResponse
    ) throws -> Value {
        let code = status(of: response)
        guard code == 200 else { throw UnexpectedStatus(code: code) }
        return try JSONDecoder().decode(type, from: data)
    }

    private static func status(of response: URLResponse) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }
}

private struct RoundDays: Decodable {
    let days: [Day]
}

private struct PracticeTopics: Decodable {
    let topics: [String]
}

private struct PracticeQuestions: Decodable {
    let questions: [Question]

    private enum CodingKeys: CodingKey {
        case questions
    }

    init(from decoder: any Decoder) throws {
        questions = try decoder.container(keyedBy: CodingKeys.self)
            .decodeReadableQuestions(forKey: .questions)
    }
}
