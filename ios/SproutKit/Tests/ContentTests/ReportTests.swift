import Foundation
import Testing

@testable import Content

@Test func sendsReportsInTheShapeTheServerReads() throws {
    let request = try ServerQuestionSource.request(
        for: QuestionReport(questionId: "sample-1", reason: .wrong),
        server: URL(string: "https://sprout.test")!)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/v1/reports")
    let sent = try JSONDecoder().decode(
        [String: String].self, from: try #require(request.httpBody))
    let expected = try JSONDecoder().decode(
        [String: String].self, from: Data(contentsOf: shared("sample-report.json")))
    #expect(sent == expected)
}
