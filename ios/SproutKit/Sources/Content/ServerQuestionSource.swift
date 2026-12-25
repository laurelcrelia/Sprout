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

    public func latestQuestion() async throws -> Question {
        let (data, response) = try await session.data(
            from: server.appending(path: "v1/questions/latest"))
        return try Self.question(from: data, response: response)
    }

    static func question(from data: Data, response: URLResponse) throws -> Question {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw UnexpectedStatus(code: code) }
        return try JSONDecoder().decode(Question.self, from: data)
    }
}
