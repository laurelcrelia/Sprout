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

    public func round(for day: Day) async throws -> Round? {
        let (data, response) = try await session.data(
            from: server.appending(path: "v1/rounds/\(day.rawValue)"))
        return try Self.round(from: data, response: response)
    }

    static func round(from data: Data, response: URLResponse) throws -> Round? {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { return nil }
        guard code == 200 else { throw UnexpectedStatus(code: code) }
        return try JSONDecoder().decode(Round.self, from: data)
    }
}
