import Content
import Foundation

/// Where the player's choice of practice topics and level is kept. Screens use this, never a specific store.
public protocol PracticeChoiceStore: Sendable {
    /// The topics the player chose. Empty means everything.
    func load() -> Set<String>
    func save(_ topics: Set<String>)
    /// The level the player chose. A mix if they never did.
    func loadLevel() -> PracticeLevel
    func save(level: PracticeLevel)
}

public enum PracticeChoice {
    /// The saved topics that are still offered. If none are, everything.
    public static func usable(saved: Set<String>, offered: [String]) -> Set<String> {
        saved.intersection(offered)
    }
}

/// Keeps the choice on the phone.
public struct UserDefaultsPracticeChoiceStore: PracticeChoiceStore, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "practiceTopics"
    private let levelKey = "practiceLevel"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    public func save(_ topics: Set<String>) {
        defaults.set(topics.sorted(), forKey: key)
    }

    public func loadLevel() -> PracticeLevel {
        defaults.string(forKey: levelKey).flatMap(PracticeLevel.init(rawValue:)) ?? .mix
    }

    public func save(level: PracticeLevel) {
        defaults.set(level.rawValue, forKey: levelKey)
    }
}
