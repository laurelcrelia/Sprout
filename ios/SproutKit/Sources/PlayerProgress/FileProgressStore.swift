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
