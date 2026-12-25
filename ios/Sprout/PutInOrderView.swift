import Content
import QuizRules
import SwiftUI

struct PutInOrderView: View {
    @State private var attempt: PutInOrderAttempt

    private let onAnswer: (Bool) -> Void

    init(_ question: PutInOrder, onAnswer: @escaping (Bool) -> Void) {
        self.onAnswer = onAnswer
        _attempt = State(
            initialValue: PutInOrderAttempt(question, startOrder: question.items.shuffled()))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(attempt.isChecked ? "The right order:" : "Use the arrows to put these in order, earliest or first at the top.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ForEach(Array(attempt.order.enumerated()), id: \.element) { index, item in
                HStack {
                    Text("\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                    Text(item).multilineTextAlignment(.leading)
                    Spacer()
                    if attempt.isChecked {
                        if item == attempt.question.items[index] {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                .accessibilityLabel("In the right place")
                        } else {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                                .accessibilityLabel("In the wrong place")
                        }
                    } else {
                        Button("Move up", systemImage: "arrow.up") {
                            attempt.move(from: index, to: index - 1)
                        }
                        .disabled(index == 0)
                        Button("Move down", systemImage: "arrow.down") {
                            attempt.move(from: index, to: index + 1)
                        }
                        .disabled(index == attempt.order.count - 1)
                    }
                }
                .labelStyle(.iconOnly)
                .font(.headline)
                .padding()
                .background(.quaternary, in: .rect(cornerRadius: 16))
            }

            if attempt.isChecked {
                if attempt.isCorrect == false {
                    Text(attempt.question.answer).font(.subheadline)
                }
            } else {
                Button("Check") {
                    attempt.check()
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
