import Content

/// One player's go at a guess-the-number question. The player slides, then confirms once.
public struct NumberGuessAttempt: Equatable, Sendable {
    public let question: NumberGuess
    public private(set) var guess: Int
    /// Confirming is only possible once the player has made a guess.
    public private(set) var hasMoved = false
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
        let snapped = Self.snapped(number, to: question)
        if snapped != guess { hasMoved = true }
        guess = snapped
    }

    /// Moves one big step, for players who can't drag. No step is bigger than the tolerance, so
    /// every right answer can be reached.
    public mutating func move(up: Bool) {
        let bigStep = Swift.max(question.tolerance / question.step, 1) * question.step
        setGuess(up ? guess + bigStep : guess - bigStep)
    }

    public mutating func confirm() {
        guard hasMoved else { return }
        isConfirmed = true
    }

    private static func snapped(_ number: Int, to question: NumberGuess) -> Int {
        // The ends count too, even when the last notch falls short of or past them.
        guard number > question.min else { return question.min }
        guard number < question.max else { return question.max }
        let notches = Double(number - question.min) / Double(question.step)
        let notch = Swift.min(question.min + Int(notches.rounded()) * question.step, question.max)
        // There was no year 0.
        return question.unit == "year" && notch == 0 ? 1 : notch
    }
}
