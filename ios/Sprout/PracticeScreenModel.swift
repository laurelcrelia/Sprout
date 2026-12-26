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
    private let progress: any ProgressStore
    /// Rounds already fetched, so that practice asks for each one only once.
    private var earlierRounds: [Day: Round] = [:]
    private static let fromEarlierRounds = 3

    init(source: any QuestionSource, progress: any ProgressStore, choice: any PracticeChoiceStore) {
        self.source = source
        self.progress = progress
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
            var questions = try await source.practiceQuestions(topics: chosenTopics, level: chosenLevel)
            guard number == loadNumber else { return }
            let earlier = await questionsFromEarlierRounds()
            guard number == loadNumber else { return }
            questions = (questions + earlier).shuffled()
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

    /// A few map, put-in-order and guess-the-number questions from one finished round.
    /// Nothing when there are none, or when the round can't be fetched.
    private func questionsFromEarlierRounds() async -> [Question] {
        guard chosenLevel == .mix else { return [] }
        let records = (try? progress.records()) ?? []
        guard let day = EarlierRoundQuestions.finishedDays(in: records).randomElement() else { return [] }
        if earlierRounds[day] == nil {
            // A stand-in for a round that isn't ready would be another day's, which may not be finished.
            guard let round = try? await source.round(for: day), round.day == day else { return [] }
            earlierRounds[day] = round
        }
        let found = EarlierRoundQuestions.practiceQuestions(
            from: earlierRounds[day]!, topics: chosenTopics, level: chosenLevel)
        return Array(found.shuffled().prefix(Self.fromEarlierRounds))
    }

    func answer(correctly isCorrect: Bool) {
        play.answerCurrent(correctly: isCorrect)
    }

    func moveOn() async {
        play.moveOn()
        await loadIfNeeded()
    }
}
