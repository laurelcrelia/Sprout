import Content
import QuizRules
import SwiftUI

struct NumberGuessView: View {
    @State private var attempt: NumberGuessAttempt

    private let onAnswer: (Bool) -> Void

    init(_ question: NumberGuess, onAnswer: @escaping (Bool) -> Void) {
        self.onAnswer = onAnswer
        _attempt = State(initialValue: NumberGuessAttempt(question))
    }

    private var question: NumberGuess { attempt.question }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question.format(attempt.guess))
                .font(.largeTitle.bold())
                .monospacedDigit()
                .accessibilityHidden(true)

            Slider(
                value: Binding(
                    get: { Double(attempt.guess) },
                    set: { attempt.setGuess(Int($0.rounded())) }),
                in: Double(question.min)...Double(question.max),
                step: Double(question.step)
            ) {
                Text("Your guess")
            } minimumValueLabel: {
                Text(question.format(question.min)).font(.caption)
            } maximumValueLabel: {
                Text(question.format(question.max)).font(.caption)
            }
            .disabled(attempt.isConfirmed)
            .accessibilityValue(question.format(attempt.guess))
            .accessibilityHint("Swipe up or down to change your guess")

            if let isCorrect = attempt.isCorrect {
                Text(
                    isCorrect
                        ? "Right! You were \(question.formatGap(attempt.difference)) off."
                        : "\(question.formatGap(attempt.difference)) off. The answer is \(question.answer)."
                )
                .font(.headline)
            } else {
                Text("Slide to your guess. Close is good enough.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Confirm") {
                    attempt.confirm()
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }
}
