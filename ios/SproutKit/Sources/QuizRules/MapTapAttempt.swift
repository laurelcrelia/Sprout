import Content

/// One player's go at a map question. Only the first tap counts.
public struct MapTapAttempt: Sendable {
    public let question: MapTap
    public private(set) var distanceKm: Double?

    public init(_ question: MapTap) {
        self.question = question
    }

    /// `nil` until the player has tapped.
    public var isCorrect: Bool? {
        distanceKm.map { $0 <= question.toleranceKm }
    }

    public mutating func tap(latitude: Double, longitude: Double) {
        guard distanceKm == nil else { return }
        distanceKm = question.distanceKm(latitude: latitude, longitude: longitude)
    }
}
