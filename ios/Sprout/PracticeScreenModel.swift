import Content
import Observation
import PlayerProgress
import QuizRules

@MainActor @Observable
final class PracticeScreenModel {
    private(set) var play = PracticePlay()
    /// Only matters while there are no topics or questions to show.
    private(set) var couldNotLoad = false
    /// True while the player is choosing topics, before any question is shown.
    private(set) var isChoosing = true
    private(set) var offeredTopics: [String] = []
    /// True once the topics are known, so that the choice can be shown.
    private(set) var topicsLoaded = false
    /// Empty means everything.
    private(set) var chosenTopics: Set<String> = []
    private(set) var chosenLevel: PracticeLevel = .mix
    /// True when nothing at all matches the choice.
    private(set) var noMatches = false
    /// How many questions match the choice, when there are only a few. They come back more than once.
    private(set) var fewMatches: Int?
    private var isLoading = false
    private static let batchSize = 10
    /// Goes up when the topics change, so that questions asked for earlier are ignored.
    private var loadNumber = 0
    private let source: any QuestionSource
    private let choice: any PracticeChoiceStore

    init(source: any QuestionSource, choice: any PracticeChoiceStore) {
        self.source = source
        self.choice = choice
        chosenTopics = choice.load()
        chosenLevel = choice.loadLevel()
    }

    /// Looks up the topics. With only one or none to choose between, only the level is offered.
    func start() async {
        guard isChoosing, !topicsLoaded else { return }
        couldNotLoad = false
        do {
            let topics = try await source.practiceTopics()
            offeredTopics = topics.count > 1 ? topics : []
            chosenTopics = PracticeChoice.usable(saved: chosenTopics, offered: offeredTopics)
            topicsLoaded = true
        } catch {
            couldNotLoad = true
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

    func choose(_ level: PracticeLevel) {
        chosenLevel = level
    }

    /// Practises the chosen topics and level, and remembers them for next time.
    func startPractising() async {
        choice.save(chosenTopics)
        choice.save(level: chosenLevel)
        isChoosing = false
        await loadIfNeeded()
    }

    func changeChoice() {
        play = PracticePlay()
        loadNumber += 1
        isLoading = false
        couldNotLoad = false
        noMatches = false
        fewMatches = nil
        isChoosing = true
    }

    func loadIfNeeded() async {
        guard !isChoosing, play.needsMore, !isLoading else { return }
        isLoading = true
        couldNotLoad = false
        let number = loadNumber
        do {
            let questions = try await source.practiceQuestions(topics: chosenTopics, level: chosenLevel)
            guard number == loadNumber else { return }
            if play.current == nil {
                noMatches = questions.isEmpty
                let isNarrowed = chosenLevel != .mix || !chosenTopics.isEmpty
                fewMatches = isNarrowed && (1..<Self.batchSize).contains(questions.count) ? questions.count : nil
            }
            play.add(questions)
        } catch {
            guard number == loadNumber else { return }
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
