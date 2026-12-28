import Content
import Foundation
import Testing

@testable import PlayerProgress

struct ProfileSummaryTests {
    private func record(_ day: String, count: Int, answers: [Bool]) -> RoundRecord {
        var r = RoundRecord(day: Day(rawValue: day), questionCount: count)
        for (i, ok) in answers.enumerated() { r.add(questionID: "\(day)-\(i)", isCorrect: ok) }
        return r
    }

    @Test func startsEmpty() {
        let s = ProfileSummary(records: [])
        #expect(s.finishedRounds == 0 && s.correct == 0 && !s.hasPlayed)
    }

    @Test func countsFinishedRoundsAndRightAnswers() {
        let s = ProfileSummary(records: [
            record("2026-01-01", count: 2, answers: [true, false]),
            record("2026-01-02", count: 3, answers: [true]),
        ])
        #expect(s.finishedRounds == 1)
        #expect(s.answered == 3)
        #expect(s.correct == 2)
        #expect(s.hasPlayed)
    }

    @Test func aDayKeepsItsFirstResult() {
        var r = record("2026-01-01", count: 1, answers: [false])
        r.add(questionID: "2026-01-01-0", isCorrect: true)
        #expect(ProfileSummary(records: [r]).correct == 0)
    }
}

struct PracticeCountingTests {
    private func daily(_ answers: [(String, Bool, String)]) -> RoundRecord {
        var r = RoundRecord(day: Day(rawValue: "2026-01-01"), questionCount: answers.count)
        for a in answers { r.add(questionID: a.0, isCorrect: a.1, topic: a.2, at: Date(timeIntervalSince1970: 0)) }
        return r
    }

    private func practised(_ id: String, _ ok: Bool, _ topic: String, at seconds: Double = 0) -> PracticeAnswer {
        PracticeAnswer(
            questionID: id, topic: topic, isCorrect: ok, answeredAt: Date(timeIntervalSince1970: seconds))
    }

    private func newFolder() -> URL {
        URL.temporaryDirectory.appending(path: UUID().uuidString)
    }

    @Test func countsDailyAndPracticeTogether() {
        let records = [daily([("a", true, "history"), ("b", false, "history")])]
        let practice = [practised("p1", true, "history"), practised("p2", true, "geography")]
        let profile = ProfileSummary(records: records, practice: practice)
        #expect(profile.answered == 4 && profile.correct == 3)
        #expect(profile.finishedRounds == 1)
        let topics = TopicSummary(records: records, practice: practice)
        #expect(topics.topics.first { $0.topic == "history" }?.answered == 3)
        #expect(topics.topics.first { $0.topic == "geography" }?.correct == 1)
    }

    @Test func onlyPracticingStillShowsAScoreButNoRounds() {
        let profile = ProfileSummary(records: [], practice: [practised("p", false, "art")])
        #expect(profile.hasPlayed && profile.answered == 1 && profile.correct == 0)
        #expect(profile.finishedRounds == 0)
    }

    @Test func theLatestPracticeAnswerCounts() {
        let practice = [practised("p", true, "art", at: 2), practised("p", false, "art", at: 1)]
        let profile = ProfileSummary(records: [], practice: practice)
        #expect(profile.answered == 1 && profile.correct == 1)
    }

    @Test func aLaterWrongAnswerLowersTheScore() {
        let practice = [practised("p", true, "art", at: 1), practised("p", false, "art", at: 2)]
        let profile = ProfileSummary(records: [], practice: practice)
        #expect(profile.answered == 1 && profile.correct == 0)
    }

    @Test func answeringADailyQuestionAgainReplacesItsAnswerInTheProfileOnly() {
        let records = [daily([("a", false, "history")])]
        let again = [practised("a", true, "history", at: 1)]
        let profile = ProfileSummary(records: records, practice: again)
        #expect(profile.answered == 1 && profile.correct == 1)
        let topic = TopicSummary(records: records, practice: again).topics[0]
        #expect(topic.answered == 1 && topic.correct == 1)
        #expect(records[0].correctCount == 0)
    }

    @Test func aDailyAnswerGivenLaterReplacesAnEarlierOne() {
        let practice = [practised("a", false, "history", at: -1)]
        let profile = ProfileSummary(records: [daily([("a", true, "history")])], practice: practice)
        #expect(profile.answered == 1 && profile.correct == 1)
    }

    @Test func natureAndScienceAndNatureAreOneTopic() {
        let records = [daily([("a", true, "science and nature")])]
        let topics = TopicSummary(records: records, practice: [practised("p", false, "nature")])
        #expect(topics.topics.count == 1)
        #expect(topics.topics[0].topic == "science and nature")
        #expect(topics.topics[0].answered == 2 && topics.topics[0].correct == 1)
    }

    @Test func practiceAnswersAreKeptAfterTheAppIsClosed() throws {
        let folder = newFolder()
        try FileProgressStore(folder: folder).save(practised("p1", true, "art", at: 1))
        try FileProgressStore(folder: folder).save(practised("p2", false, "nature", at: 2))
        let saved = try FileProgressStore(folder: folder).practiceAnswers()
        #expect(saved.map(\.questionID) == ["p1", "p2"])
        #expect(try FileProgressStore(folder: folder).records().isEmpty)
    }

    @Test func practiceNeverChangesDailyProgress() throws {
        let folder = newFolder()
        let store = FileProgressStore(folder: folder)
        try store.save(daily([("a", true, "history")]))
        let before = try Data(contentsOf: folder.appending(path: "progress.json"))
        try store.save(practised("p", true, "art"))
        #expect(try Data(contentsOf: folder.appending(path: "progress.json")) == before)
    }

    @Test func aCutOffLastLineDoesNotLoseTheOthers() throws {
        let folder = newFolder()
        let store = FileProgressStore(folder: folder)
        try store.save(practised("p1", true, "art"))
        let handle = try FileHandle(forWritingTo: folder.appending(path: "practice-answers.jsonl"))
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("cut off".utf8))
        try handle.close()
        try store.save(practised("p2", true, "art"))
        #expect(try store.practiceAnswers().map(\.questionID) == ["p1", "p2"])
    }

    /// A progress.json saved by the version before practice was counted.
    @Test func progressSavedBeforePracticeWasCountedStaysAsItIs() throws {
        let folder = newFolder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let json = """
            {"version": 1, "rounds": [{"day": "2026-12-31", "questionCount": 1, "answers": [
                {"questionID": "a", "isCorrect": true, "answeredAt": 788918400, "topic": "history"}
            ]}]}
            """
        try Data(json.utf8).write(to: folder.appending(path: "progress.json"))
        let store = FileProgressStore(folder: folder)
        #expect(try store.practiceAnswers().isEmpty)
        try store.save(practised("p", true, "art"))
        #expect(try store.records().count == 1)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(!files.contains { $0.hasPrefix("progress-unreadable") })
    }
}

struct ProfileViewTests {
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: s) }

    private func daily(_ answers: [(String, Bool, String)]) -> RoundRecord {
        var r = RoundRecord(day: Day(rawValue: "2026-01-01"), questionCount: answers.count)
        for a in answers { r.add(questionID: a.0, isCorrect: a.1, topic: a.2, at: at(0)) }
        return r
    }

    private func practised(_ id: String, _ ok: Bool, _ topic: String, at seconds: Double = 0) -> PracticeAnswer {
        PracticeAnswer(questionID: id, topic: topic, isCorrect: ok, answeredAt: at(seconds))
    }

    /// Two daily questions (one replayed, one met again in practice) and two ready-made practice ones.
    private var records: [RoundRecord] { [daily([("a", false, "history"), ("b", true, "art")])] }
    private var practice: [PracticeAnswer] {
        [
            practised("a", true, "history", at: 1),  // daily question, replayed
            practised("b", false, "art", at: 2),  // daily question, came back in practice
            practised("practice-1", true, "nature", at: 3),
            practised("practice-2", false, "nature", at: 4),
        ]
    }

    @Test func dailyCountsOnlyDailyQuestionsByTheirLatestAnswer() {
        let p = ProfileSummary(records: records, practice: practice, view: .daily)
        #expect(p.answered == 2 && p.correct == 1)
        let t = TopicSummary(records: records, practice: practice, view: .daily)
        #expect(t.topics.map(\.topic).sorted() == ["art", "history"])
    }

    @Test func practiceCountsOnlyReadyMadeQuestionsAndHasNoRounds() {
        let p = ProfileSummary(records: records, practice: practice, view: .practice)
        #expect(p.answered == 2 && p.correct == 1 && p.finishedRounds == 0)
        let t = TopicSummary(records: records, practice: practice, view: .practice)
        #expect(t.topics.map(\.topic) == ["science and nature"] && t.topics[0].answered == 2)
    }

    @Test func dailyAndPracticeAddUpToAll() {
        let all = ProfileSummary(records: records, practice: practice)
        let daily = ProfileSummary(records: records, practice: practice, view: .daily)
        let practiced = ProfileSummary(records: records, practice: practice, view: .practice)
        #expect(all.answered == daily.answered + practiced.answered)
        #expect(all.correct == daily.correct + practiced.correct)
        #expect(all == ProfileSummary(records: records, practice: practice, view: .all))
    }

    @Test func anEmptyViewHasNotPlayed() {
        #expect(!ProfileSummary(records: records, view: .practice).hasPlayed)
        #expect(TopicSummary(records: records, view: .practice).topics.isEmpty)
        let onlyPractice = [practised("practice-1", true, "art")]
        #expect(!ProfileSummary(records: [], practice: onlyPractice, view: .daily).hasPlayed)
    }

    @Test func finishedRoundsShowInAllAndDaily() {
        let finished = [daily([("a", true, "history")])]
        #expect(ProfileSummary(records: finished, view: .all).finishedRounds == 1)
        #expect(ProfileSummary(records: finished, view: .daily).finishedRounds == 1)
    }
}
