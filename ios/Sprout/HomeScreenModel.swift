import Content
import Foundation
import Observation
import OSLog
import PlayerProgress

@MainActor @Observable
final class HomeScreenModel {
    private(set) var overview: RoundOverview
    private(set) var profile = ProfileSummary(records: [])
    private(set) var topics = TopicSummary(records: [])
    private(set) var isLoading = false
    private(set) var couldNotLoad = false
    private var days: [Day] = []
    private let source: any QuestionSource
    private let progress: any ProgressStore

    private let practiceChoice: any PracticeChoiceStore

    init(
        source: any QuestionSource, progress: any ProgressStore,
        practiceChoice: any PracticeChoiceStore = UserDefaultsPracticeChoiceStore()
    ) {
        self.source = source
        self.progress = progress
        self.practiceChoice = practiceChoice
        overview = RoundOverview(days: [], records: [], today: Day(.now))
    }

    func load() async {
        showProgress()
        guard !isLoading else { return }
        isLoading = true
        do {
            days = try await source.roundDays(through: Day(.now))
            couldNotLoad = false
        } catch {
            couldNotLoad = true
        }
        isLoading = false
        showProgress()
    }

    /// Picks up what the player has just answered.
    func showProgress() {
        var records: [RoundRecord] = []
        do {
            records = try progress.records()
        } catch {
            Logger().error("Couldn't read progress: \(error)")
        }
        overview = RoundOverview(days: days, records: records, today: Day(.now))
        var practice: [PracticeAnswer] = []
        do {
            practice = try progress.practiceAnswers()
        } catch {
            Logger().error("Couldn't read practice answers: \(error)")
        }
        profile = ProfileSummary(records: records, practice: practice)
        topics = TopicSummary(records: records, practice: practice)
    }

    func round(for day: Day) -> RoundScreenModel {
        RoundScreenModel(day: day, source: source, progress: progress, practiceChoice: practiceChoice)
    }

    func practice() -> PracticeScreenModel {
        PracticeScreenModel(source: source, progress: progress, choice: practiceChoice)
    }
}
