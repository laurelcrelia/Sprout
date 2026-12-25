import Foundation

/// Where the player's choice of practice topics is kept. Screens use this, never a specific store.
public protocol PracticeChoiceStore: Sendable {
    /// The topics the player chose. Empty means everything.
    func load() -> Set<String>
    func save(_ topics: Set<String>)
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

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    public func save(_ topics: Set<String>) {
        defaults.set(topics.sorted(), forKey: key)
    }
}
