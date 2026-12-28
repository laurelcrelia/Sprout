import Content
import Foundation

/// Keeps progress in one file on the phone.
public struct FileProgressStore: ProgressStore {
    private struct Contents: Codable {
        /// Raise this if the format changes in a way that needs older files to be converted.
        var version = 1
        var rounds: [RoundRecord] = []
    }

    private let file: URL

    public init(folder: URL) {
        file = folder.appending(path: "progress.json")
    }

    public func record(for day: Day) throws -> RoundRecord? {
        try read().rounds.first { $0.day == day }
    }

    public func records() throws -> [RoundRecord] {
        try read().rounds
    }

    public func save(_ record: RoundRecord) throws {
        var contents = try readOrSetAside()
        contents.rounds.removeAll { $0.day == record.day }
        contents.rounds.append(record)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(contents).write(to: file, options: .atomic)
    }

    /// Practice answers live in their own file, one JSON line each, so progress.json stays as it was
    /// and saving an answer only adds a line, however many there are.
    private var practiceFile: URL {
        file.deletingLastPathComponent().appending(path: "practice-answers.jsonl")
    }

    public func practiceAnswers() throws -> [PracticeAnswer] {
        guard FileManager.default.fileExists(atPath: practiceFile.path) else { return [] }
        let decoder = JSONDecoder()
        // A line that can't be read (say, cut short when the phone shut down) is skipped, not fatal.
        return try Data(contentsOf: practiceFile)
            .split(separator: UInt8(ascii: "\n"))
            .compactMap { try? decoder.decode(PracticeAnswer.self, from: Data($0)) }
    }

    public func save(_ answer: PracticeAnswer) throws {
        try FileManager.default.createDirectory(
            at: practiceFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        var line = try JSONEncoder().encode(answer)
        line.append(UInt8(ascii: "\n"))
        if !FileManager.default.fileExists(atPath: practiceFile.path) {
            try line.write(to: practiceFile, options: .atomic)
            return
        }
        let handle = try FileHandle(forWritingTo: practiceFile)
        defer { try? handle.close() }
        try handle.seekToEnd()
        // Starts a new line even if the last write was cut short.
        try handle.write(contentsOf: Data("\n".utf8) + line)
    }

    private func read() throws -> Contents {
        guard FileManager.default.fileExists(atPath: file.path) else { return Contents() }
        return try JSONDecoder().decode(Contents.self, from: Data(contentsOf: file))
    }

    /// Never writes over a file it can't read: moves it aside, so the progress in it can be rescued.
    private func readOrSetAside() throws -> Contents {
        do {
            return try read()
        } catch is DecodingError {
            let aside = file.deletingLastPathComponent()
                .appending(path: "progress-unreadable-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: file, to: aside)
            return Contents()
        }
    }
}
