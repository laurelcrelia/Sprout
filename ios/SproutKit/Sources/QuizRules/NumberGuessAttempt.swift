import Content

/// One player's go at a guess-the-number question. The player slides, then confirms once.
public struct NumberGuessAttempt: Equatable, Sendable {
    public let question: NumberGuess
    public private(set) var guess: Int
    public private(set) var isConfirmed = false

    /// Starts in the middle of the slider.
    public init(_ question: NumberGuess) {
        self.question = question
        guess = Self.snapped((question.min + question.max) / 2, to: question)
    }

    /// `nil` until the player has confirmed.
    public var isCorrect: Bool? {
        isConfirmed ? difference <= question.tolerance : nil
    }

    /// How far the guess is from the right number.
    public var difference: Int { abs(guess - question.value) }

    /// Moves to the nearest notch of the slider. Does nothing once confirmed.
    public mutating func setGuess(_ number: Int) {
        guard !isConfirmed else { return }
        guess = Self.snapped(number, to: question)
    }

    public mutating func confirm() {
        isConfirmed = true
    }

    private static func snapped(_ number: Int, to question: NumberGuess) -> Int {
        let clamped = Swift.min(Swift.max(number, question.min), question.max)
        let notches = Double(clamped - question.min) / Double(question.step)
        return question.min + Int(notches.rounded()) * question.step
    }
}
