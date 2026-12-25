import Content
import Observation
import QuizRules

@MainActor @Observable
final class PracticeScreenModel {
    private(set) var play = PracticePlay()
    /// Only matters once there is no question left to show.
    private(set) var couldNotLoad = false
    private var isLoading = false
    private let source: any QuestionSource

    init(source: any QuestionSource) {
        self.source = source
    }

    func loadIfNeeded() async {
        guard play.needsMore, !isLoading else { return }
        isLoading = true
        couldNotLoad = false
        do {
            play.add(try await source.practiceQuestions())
        } catch {
            couldNotLoad = true
        }
        isLoading = false
    }

    func answer(correctly isCorrect: Bool) {
        play.answerCurrent(correctly: isCorrect)
    }

    func moveOn() async {
        play.moveOn()
        await loadIfNeeded()
    }
}
