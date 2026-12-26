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
            Text(attempt.isChecked ? "Your order:" : "Use the arrows to put these in order, earliest or first at the top.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ForEach(Array(attempt.order.enumerated()), id: \.element) { index, item in
                HStack {
                    Text("\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                    Text(item).multilineTextAlignment(.leading)
                    Spacer()
                    if attempt.isChecked {
                        if item == attempt.question.items[index] {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Mode.dailyColor)
                                .accessibilityLabel("In the right place")
                        } else {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                                .accessibilityLabel("In the wrong place")
                        }
                    } else {
                        Button {
                            attempt.move(from: index, to: index - 1)
                        } label: {
                            arrow("Move up", "arrow.up")
                        }
                        .disabled(index == 0)
                        Button {
                            attempt.move(from: index, to: index + 1)
                        } label: {
                            arrow("Move down", "arrow.down")
                        }
                        .disabled(index == attempt.order.count - 1)
                    }
                }
                .labelStyle(.iconOnly)
                .font(.headline)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .frame(minHeight: 60)
                .background(.quaternary, in: .rect(cornerRadius: 16))
            }

            if !attempt.isChecked {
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

    /// Big enough to tap easily.
    private func arrow(_ title: String, _ image: String) -> some View {
        Label(title, systemImage: image)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
    }
}
