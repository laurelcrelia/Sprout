#if DEBUG
import Content
import Foundation
import PlayerProgress

extension HomeScreenModel {
    /// The app tests start the app with their own questions and no earlier progress.
    /// `nil` when the app is started in any other way.
    static func forAppTests() -> HomeScreenModel? {
        guard let text = ProcessInfo.processInfo.environment["SPROUT_TEST_QUESTIONS"] else { return nil }
        do {
            let run = UUID().uuidString
            return HomeScreenModel(
                source: try JSONDecoder().decode(AppTestQuestions.self, from: Data(text.utf8)),
                progress: FileProgressStore(folder: .temporaryDirectory.appending(path: run)),
                practiceChoice: UserDefaultsPracticeChoiceStore(defaults: UserDefaults(suiteName: run)!))
        } catch {
            fatalError("Can't read the app tests' questions: \(error)")
        }
    }
}

/// Questions handed over by the app tests, in the same form as the server sends them.
private struct AppTestQuestions: QuestionSource, Decodable {
    let round: Round
    let topics: [String]
    let practice: [Question]

    func roundDays(through day: Day) async throws -> [Day] { [round.day] }
    func round(for day: Day) async throws -> Round? { round }
    func practiceTopics() async throws -> [String] { topics }
    func practiceQuestions(
        topics: Set<String>, level: PracticeLevel, excluding: Set<String>
    ) async throws -> [Question] {
        practice.filter { !excluding.contains($0.id) }
    }
    func send(_ report: QuestionReport) async throws {}
}
#endif
