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
        /// The server has no round yet.
        case notReady
        case failed
    }

    private(set) var state = State.loading
    private let source: any QuestionSource
    private let progress: any ProgressStore

    init(source: any QuestionSource, progress: any ProgressStore) {
        self.source = source
        self.progress = progress
    }

    private var today: Day { Day(.now) }

    func load() async {
        // Works without a connection once today's round is finished.
        if let record = record(for: today), record.isFinished {
            state = .finished(record)
            return
        }
        state = .loading
        do {
            guard let round = try await source.round(for: today) else {
                state = .notReady
                return
            }
            let record = record(for: round.day)
            let play = RoundPlay(round, results: record?.results ?? [:])
            if play.current == nil, let record {
                state = .finished(record)
            } else {
                state = .playing(play)
            }
        } catch {
            state = .failed
        }
    }

    /// Looks for a new round when the player comes back, but never interrupts one.
    func refresh() async {
        switch state {
        case .loading, .playing: return
        case .finished(let record) where record.day == today: return
        case .finished, .notReady, .failed: await load()
        }
    }

    /// Practice never changes the round or its result.
    func practice() -> PracticeScreenModel {
        PracticeScreenModel(source: source)
    }

    func answer(correctly isCorrect: Bool) {
        guard case .playing(var play) = state, let question = play.current else { return }
        play.answerCurrent(correctly: isCorrect)
        state = .playing(play)

        var record = record(for: play.round.day) ?? newRecord(for: play.round)
        record.add(questionID: question.id, isCorrect: isCorrect)
        do {
            try progress.save(record)
        } catch {
            Logger().error("Couldn't save progress: \(error)")
        }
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

    private func record(for day: Day) -> RoundRecord? {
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
        for (id, isCorrect) in play.results {
            record.add(questionID: id, isCorrect: isCorrect)
        }
        return record
    }
}
