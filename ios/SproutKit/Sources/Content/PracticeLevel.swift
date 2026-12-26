/// How hard the player wants practice questions to be.
public enum PracticeLevel: String, CaseIterable, Sendable {
    case mix, easy, medium, hard

    /// What the server is asked for. `nil` is a mix of all levels.
    public var serverName: String? { self == .mix ? nil : rawValue }
}
