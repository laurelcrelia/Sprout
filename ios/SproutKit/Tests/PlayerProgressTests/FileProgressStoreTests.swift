import Content
import Foundation
import Testing

@testable import PlayerProgress

private let day = Day(rawValue: "2026-12-31")

private func emptyFolder() -> URL {
    URL.temporaryDirectory.appending(path: UUID().uuidString)
}

@Test func hasNoRecordBeforePlaying() throws {
    #expect(try FileProgressStore(folder: emptyFolder()).record(for: day) == nil)
}

@Test func remembersAnswersAfterTheAppIsClosed() throws {
    let folder = emptyFolder()
    var record = RoundRecord(day: day, questionCount: 2)
    record.add(questionID: "a", isCorrect: true)
    try FileProgressStore(folder: folder).save(record)
    record.add(questionID: "b", isCorrect: false)
    try FileProgressStore(folder: folder).save(record)

    let saved = try #require(try FileProgressStore(folder: folder).record(for: day))
    #expect(saved.results == ["a": true, "b": false])
    #expect(saved.isFinished)
    #expect(saved.correctCount == 1)
}

@Test func keepsEachDaySeparate() throws {
    let store = FileProgressStore(folder: emptyFolder())
    let other = Day(rawValue: "2027-01-01")
    try store.save(RoundRecord(day: day, questionCount: 5))
    try store.save(RoundRecord(day: other, questionCount: 4))
    #expect(try store.record(for: day)?.questionCount == 5)
    #expect(try store.record(for: other)?.questionCount == 4)
    #expect(try store.records().map(\.day) == [day, other])
}

@Test func onlyTheFirstAnswerToAQuestionCounts() {
    var record = RoundRecord(day: day, questionCount: 2)
    record.add(questionID: "a", isCorrect: false)
    record.add(questionID: "a", isCorrect: true)
    #expect(record.correctCount == 0)
    #expect(!record.isFinished)
}

/// Players' phones hold files like this one. Don't change it: add a new test for a new format.
@Test func readsTheFirstSavedFormat() throws {
    let folder = emptyFolder()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let json = """
        {"version": 1, "rounds": [{"day": "2026-12-31", "questionCount": 5, "answers": [
            {"questionID": "a", "isCorrect": true, "answeredAt": 788918400}
        ]}]}
        """
    try Data(json.utf8).write(to: folder.appending(path: "progress.json"))
    let record = try #require(try FileProgressStore(folder: folder).record(for: day))
    #expect(record.results == ["a": true])
}

@Test func keepsAFileItCannotRead() throws {
    let folder = emptyFolder()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("broken".utf8).write(to: folder.appending(path: "progress.json"))
    let store = FileProgressStore(folder: folder)
    try store.save(RoundRecord(day: day, questionCount: 5))

    #expect(try store.record(for: day) != nil)
    let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    let aside = try #require(files.first { $0.hasPrefix("progress-unreadable") })
    #expect(try Data(contentsOf: folder.appending(path: aside)) == Data("broken".utf8))
}

@Test func aRoundCanBeFinishedAfterAQuestionIsRemoved() {
    var record = RoundRecord(day: day, questionCount: 3)
    record.add(questionID: "a", isCorrect: true)
    record.add(questionID: "b", isCorrect: false)
    record.update(toQuestionIDs: ["a", "b"])
    #expect(record.isFinished)

    record.update(toQuestionIDs: ["a", "c"])
    #expect(record.results == ["a": true])
    #expect(!record.isFinished)
}
