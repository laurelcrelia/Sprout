import Content
import Observation
import OSLog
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
    /// How many questions match the choice, when there are only a few.
    private(set) var fewMatches: Int?
    /// True once there are no questions left that the player hasn't had for this choice.
    private(set) var hadEverything = false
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

    /// Back to choosing. Questions the player has had stay had, until they start over.
    func changeChoice() {
        play.changeChoice()
        resetLoading()
        isChoosing = true
    }

    /// Practises the same choice again, with every question possible again and a fresh score.
    func startOver() async {
        play = PracticePlay()
        resetLoading()
        await loadIfNeeded()
    }

    private func resetLoading() {
        loadNumber += 1
        isLoading = false
        couldNotLoad = false
        noMatches = false
        fewMatches = nil
        hadEverything = false
    }

    func loadIfNeeded() async {
        guard !isChoosing, play.needsMore, !hadEverything, !isLoading else { return }
        isLoading = true
        couldNotLoad = false
        let number = loadNumber
        let had = play.excludedIDs
        do {
            var questions = try await source.practiceQuestions(
                topics: chosenTopics, level: chosenLevel, excluding: had)
            guard number == loadNumber else { return }
            let earlier = await questionsFromEarlierRounds(excluding: had)
            guard number == loadNumber else { return }
            questions = (questions + earlier).shuffled()
            if had.isEmpty {
                noMatches = questions.isEmpty
                let isNarrowed = chosenLevel != .mix || !chosenTopics.isEmpty
                fewMatches = isNarrowed && (1..<Self.batchSize).contains(questions.count) ? questions.count : nil
            }
            // Nothing new means nothing left: the server leaves out what the player has had.
            if play.add(questions) == 0 { hadEverything = true }
        } catch {
            guard number == loadNumber else { return }
            couldNotLoad = true
        }
        isLoading = false
    }

    /// A few map, put-in-order and guess-the-number questions from one finished round.
    /// Nothing when there are none, or when the round can't be fetched.
    /// Only ones the player hasn't had. Tries the finished days in turn until one has some left.
    private func questionsFromEarlierRounds(excluding had: Set<String>) async -> [Question] {
        guard chosenLevel == .mix else { return [] }
        let records = (try? progress.records()) ?? []
        for day in EarlierRoundQuestions.finishedDays(in: records).shuffled() {
            if earlierRounds[day] == nil {
                // A stand-in for a round that isn't ready would be another day's, which may not be finished.
                guard let round = try? await source.round(for: day), round.day == day else { continue }
                earlierRounds[day] = round
            }
            let found = EarlierRoundQuestions.practiceQuestions(
                from: earlierRounds[day]!, topics: chosenTopics, level: chosenLevel
            ).filter { !had.contains($0.id) }
            if !found.isEmpty { return Array(found.shuffled().prefix(Self.fromEarlierRounds)) }
        }
        return []
    }

    func answer(correctly isCorrect: Bool) {
        guard let question = play.current, play.currentResult == nil else { return }
        play.answerCurrent(correctly: isCorrect)
        // Saved for the profile. Which answer counts is decided there: the latest to each question.
        do {
            try progress.save(
                PracticeAnswer(questionID: question.id, topic: question.topic, isCorrect: isCorrect))
        } catch {
            Logger().error("Couldn't save practice answer: \(error)")
        }
    }

    func report(_ question: Question, reason: QuestionReport.Reason) async throws {
        try await source.send(QuestionReport(questionId: question.id, reason: reason))
    }

    func moveOn() async {
        play.moveOn()
        await loadIfNeeded()
    }
}
