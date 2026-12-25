import Content
import Observation
import PlayerProgress
import QuizRules

@MainActor @Observable
final class PracticeScreenModel {
    private(set) var play = PracticePlay()
    /// Only matters once there is no question left to show.
    private(set) var couldNotLoad = false
    /// True while the player is choosing topics, before any question is shown.
    private(set) var isChoosing = true
    private(set) var offeredTopics: [String] = []
    /// Empty means everything.
    private(set) var chosenTopics: Set<String> = []
    private var isLoading = false
    private let source: any QuestionSource
    private let choice: any PracticeChoiceStore

    init(source: any QuestionSource, choice: any PracticeChoiceStore) {
        self.source = source
        self.choice = choice
        chosenTopics = choice.load()
    }

    /// Looks up the topics. If that fails, or there is nothing to choose between, goes straight to a mix.
    func start() async {
        guard isChoosing, offeredTopics.isEmpty else { return }
        if let topics = try? await source.practiceTopics(), topics.count > 1 {
            offeredTopics = topics
            chosenTopics = PracticeChoice.usable(saved: chosenTopics, offered: topics)
        } else {
            await begin(topics: [])
        }
    }

    func toggle(_ topic: String) {
        if chosenTopics.contains(topic) {
            chosenTopics.remove(topic)
        } else {
            chosenTopics.insert(topic)
        }
    }

    func chooseEverything() {
        chosenTopics = []
    }

    /// Practises the chosen topics, and remembers them for next time.
    func startPractising() async {
        choice.save(chosenTopics)
        await begin(topics: chosenTopics)
    }

    func changeTopics() {
        play = PracticePlay()
        couldNotLoad = false
        isChoosing = true
    }

    private func begin(topics: Set<String>) async {
        chosenTopics = topics
        isChoosing = false
        await loadIfNeeded()
    }

    func loadIfNeeded() async {
        guard !isChoosing, play.needsMore, !isLoading else { return }
        isLoading = true
        couldNotLoad = false
        do {
            play.add(try await source.practiceQuestions(topics: chosenTopics))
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
