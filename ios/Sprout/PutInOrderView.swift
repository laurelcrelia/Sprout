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
            Text(attempt.isChecked ? "Your order:" : "Use the arrows to move them.")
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
                .background(rowFill(at: index, item: item), in: .rect(cornerRadius: 16))
                .overlay {
                    if let colour = verdict(at: index, item: item) {
                        RoundedRectangle(cornerRadius: 16).strokeBorder(colour, lineWidth: 3)
                    }
                }
            }

            if attempt.isCorrect == false {
                rightOrder
            }

            if !attempt.isChecked {
                Button {
                    attempt.check()
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                } label: {
                    Text("Check").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Mode.dailyColor)
                .controlSize(.large)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }

    /// The right order as a numbered list, shown here so the bar below stays short.
    private var rightOrder: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The right order:")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(attempt.question.items.enumerated()), id: \.element) { index, item in
                Text("\(index + 1). \(item)")
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("\(index + 1). \(item)")
            }
        }
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
    }

    /// Green or red once checked, as in multiple choice.
    private func verdict(at index: Int, item: String) -> Color? {
        guard attempt.isChecked else { return nil }
        return item == attempt.question.items[index] ? Mode.dailyColor : .red
    }

    private func rowFill(at index: Int, item: String) -> AnyShapeStyle {
        verdict(at: index, item: item).map { AnyShapeStyle($0.opacity(0.2)) } ?? AnyShapeStyle(.quaternary)
    }

    /// Big enough to tap easily.
    private func arrow(_ title: String, _ image: String) -> some View {
        Label(title, systemImage: image)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
    }
}
