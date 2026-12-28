import Content
import Foundation
import Observation
import OSLog
import PlayerProgress
import QuizRules

@MainActor @Observable
final class RoundScreenModel {
    enum State {
        case loading
        case playing(RoundPlay)
        case finished(RoundRecord)
        /// The server has no round for this day.
        case notReady
        case failed
    }

    let day: Day
    private(set) var state = State.loading
    private let source: any QuestionSource
    private let progress: any ProgressStore
    private let practiceChoice: any PracticeChoiceStore
    private var isReplay = false

    init(
        day: Day, source: any QuestionSource, progress: any ProgressStore,
        practiceChoice: any PracticeChoiceStore = UserDefaultsPracticeChoiceStore()
    ) {
        self.day = day
        self.source = source
        self.progress = progress
        self.practiceChoice = practiceChoice
    }

    /// The screen may ask for this again when it comes back into view, which must not restart a round.
    func loadFirstTime() async {
        if case .loading = state { await load() }
    }

    func load() async {
        // The first result is kept, and shows without a connection.
        var record = isReplay ? nil : savedRecord
        if let record, record.isFinished {
            state = .finished(record)
            return
        }
        state = .loading
        do {
            // The server may answer with an earlier day's round if this one is gone.
            guard let round = try await source.round(for: day), round.day == day else {
                state = .notReady
                return
            }
            let saved = record
            record?.update(toQuestionIDs: round.questions.map(\.id))
            if let record, record != saved { save(record) }
            let play = RoundPlay(round, results: record?.results ?? [:])
            state = play.current == nil ? .finished(finishedRecord(of: play)) : .playing(play)
        } catch {
            state = .failed
        }
    }

    /// Starts over. The day keeps its first result, and the profile counts the new answers.
    func playAgain() async {
        isReplay = true
        await load()
    }

    /// The first result, while showing the result of a replay.
    var firstResult: RoundRecord? {
        isReplay ? savedRecord : nil
    }

    /// Practice never changes the round or its result.
    func practice() -> PracticeScreenModel {
        PracticeScreenModel(source: source, progress: progress, choice: practiceChoice)
    }

    func answer(correctly isCorrect: Bool) {
        guard case .playing(var play) = state, let question = play.current else { return }
        play.answerCurrent(correctly: isCorrect)
        state = .playing(play)
        guard !isReplay else {
            // Counts in the profile only. The day keeps its first result.
            do {
                try progress.save(
                    PracticeAnswer(questionID: question.id, topic: question.topic, isCorrect: isCorrect))
            } catch {
                Logger().error("Couldn't save replayed answer: \(error)")
            }
            return
        }

        var record = savedRecord ?? newRecord(for: play.round)
        record.add(questionID: question.id, isCorrect: isCorrect, topic: question.topic)
        save(record)
    }

    func report(_ question: Question, reason: QuestionReport.Reason) async throws {
        try await source.send(QuestionReport(questionId: question.id, reason: reason))
    }

    func moveOn() {
        guard case .playing(var play) = state else { return }
        play.moveOn()
        if play.current == nil {
            state = .finished(finishedRecord(of: play))
        } else {
            state = .playing(play)
        }
    }

    private func save(_ record: RoundRecord) {
        do {
            try progress.save(record)
        } catch {
            Logger().error("Couldn't save progress: \(error)")
        }
    }

    private var savedRecord: RoundRecord? {
        do {
            return try progress.record(for: day)
        } catch {
            Logger().error("Couldn't read progress: \(error)")
            return nil
        }
    }

    private func newRecord(for round: Round) -> RoundRecord {
        RoundRecord(day: round.day, questionCount: round.questions.count)
    }

    /// Taken from the round just played, so the result shows even if saving failed.
    private func finishedRecord(of play: RoundPlay) -> RoundRecord {
        var record = newRecord(for: play.round)
        // In the order of the questions, so the marks match them.
        for question in play.round.questions {
            if let isCorrect = play.results[question.id] {
                record.add(questionID: question.id, isCorrect: isCorrect)
            }
        }
        return record
    }
}
