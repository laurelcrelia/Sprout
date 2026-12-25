import Content
import QuizRules
import SwiftUI

struct MultipleChoiceView: View {
    @State private var attempt: MultipleChoiceAttempt

    private let onAnswer: (Bool) -> Void

    init(_ question: MultipleChoice, onAnswer: @escaping (Bool) -> Void) {
        self.onAnswer = onAnswer
        _attempt = State(initialValue: MultipleChoiceAttempt(question))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(attempt.question.choices.enumerated()), id: \.offset) { index, choice in
                Button {
                    attempt.choose(index)
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                } label: {
                    HStack {
                        Text(choice)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        mark(for: index)
                    }
                    .font(.headline)
                    .padding()
                    .background(.quaternary, in: .rect(cornerRadius: 16))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(attempt.chosenIndex != nil)
            }

            if let isCorrect = attempt.isCorrect {
                Text(isCorrect ? "That's right!" : "Not quite. It's \(answer).")
                    .font(.title3.bold())
                    .padding(.top, 12)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }

    private var answer: String {
        attempt.question.choices[attempt.question.answerIndex]
    }

    @ViewBuilder
    private func mark(for index: Int) -> some View {
        if attempt.chosenIndex != nil {
            if index == attempt.question.answerIndex {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Right answer")
            } else if index == attempt.chosenIndex {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .accessibilityLabel("Your answer")
            }
        }
    }
}
