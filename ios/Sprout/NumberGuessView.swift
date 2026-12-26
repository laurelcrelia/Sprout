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
            VStack(alignment: .leading, spacing: 0) {
                Text("Your guess")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(question.format(attempt.guess))
                    .font(.largeTitle.bold())
                    .monospacedDigit()
            }
            .accessibilityHidden(true)

            Slider(
                value: Binding(
                    get: { Double(attempt.guess) },
                    set: { attempt.setGuess(Int($0.rounded())) }),
                in: Double(question.min)...Double(question.max)
            ) {
                Text("Your guess")
            } minimumValueLabel: {
                Text(question.formatWithoutUnit(question.min)).font(.caption)
            } maximumValueLabel: {
                Text(question.formatWithoutUnit(question.max)).font(.caption)
            }
            .disabled(attempt.isConfirmed)
            // Replaces the slider's own steps, which are too small for VoiceOver.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your guess")
            .accessibilityValue(question.format(attempt.guess))
            .accessibilityHint("Swipe up or down to change your guess")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: attempt.move(up: true)
                case .decrement: attempt.move(up: false)
                @unknown default: break
                }
            }

            if attempt.isConfirmed {
                // The bar below shows the answer.
                Text(
                    attempt.difference == 0
                        ? "Exactly right!"
                        : "You were \(question.formatGap(attempt.difference)) off."
                )
                .font(.headline)
            } else {
                Text("Slide to your guess. Close is good enough.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button {
                    attempt.confirm()
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                } label: {
                    Text("Confirm").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Mode.dailyColor)
                .controlSize(.large)
                .disabled(!attempt.hasMoved)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }
}
