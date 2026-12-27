import Foundation
import Testing

@testable import PlayerProgress

@Test func remembersTheChosenTopics() throws {
    let name = "PracticeChoiceTests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }

    #expect(UserDefaultsPracticeChoiceStore(defaults: defaults).load().isEmpty)
    UserDefaultsPracticeChoiceStore(defaults: defaults).save(["art", "film"])
    #expect(UserDefaultsPracticeChoiceStore(defaults: defaults).load() == ["art", "film"])
}

@Test func remembersTheChosenLevel() throws {
    let name = "PracticeChoiceTests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }

    #expect(UserDefaultsPracticeChoiceStore(defaults: defaults).loadLevel() == .mix)
    UserDefaultsPracticeChoiceStore(defaults: defaults).save(level: .hard)
    #expect(UserDefaultsPracticeChoiceStore(defaults: defaults).loadLevel() == .hard)
    defaults.set("impossible", forKey: "practiceLevel")
    #expect(UserDefaultsPracticeChoiceStore(defaults: defaults).loadLevel() == .mix)
}

@Test func startButtonSaysWhatWillBePractised() {
    #expect(PracticeChoice.startLabel(topicCount: 0) == "Practise everything")
    #expect(PracticeChoice.startLabel(topicCount: 1) == "Practise 1 topic")
    #expect(PracticeChoice.startLabel(topicCount: 2) == "Practise 2 topics")
}

@Test func dropsSavedTopicsThatAreNoLongerOffered() {
    #expect(PracticeChoice.usable(saved: ["art", "gone"], offered: ["art", "film"]) == ["art"])
    #expect(PracticeChoice.usable(saved: ["gone"], offered: ["art"]).isEmpty)
    #expect(PracticeChoice.usable(saved: [], offered: ["art"]).isEmpty)
}
