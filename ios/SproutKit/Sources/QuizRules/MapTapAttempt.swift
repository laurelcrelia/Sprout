import Content

/// One player's go at a map question. The player places a pin, can move it, then checks once.
public struct MapTapAttempt: Sendable {
    public let question: MapTap
    /// Where the pin is, if the player has placed one.
    public private(set) var pin: (latitude: Double, longitude: Double)?
    public private(set) var distanceKm: Double?

    public init(_ question: MapTap) {
        self.question = question
    }

    /// Checking is only possible once there is a pin.
    public var canCheck: Bool { pin != nil && distanceKm == nil }

    /// `nil` until the player has checked.
    public var isCorrect: Bool? {
        distanceKm.map { $0 <= question.toleranceKm }
    }

    /// Places the pin, or moves it. Does nothing once checked.
    public mutating func placePin(latitude: Double, longitude: Double) {
        guard distanceKm == nil else { return }
        pin = (latitude, longitude)
    }

    public mutating func check() {
        guard canCheck, let pin else { return }
        distanceKm = question.distanceKm(latitude: pin.latitude, longitude: pin.longitude)
    }
}
