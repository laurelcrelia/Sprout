import Content
import QuizRules
import SwiftUI

struct MultipleChoiceView: View {
    @State private var attempt: MultipleChoiceAttempt

    private let onAnswer: (Bool) -> Void
    /// Asks the page to bring a row into view, moving no more than needed.
    private let show: (Int) -> Void

    init(
        _ question: MultipleChoice, onAnswer: @escaping (Bool) -> Void,
        show: @escaping (Int) -> Void
    ) {
        self.onAnswer = onAnswer
        self.show = show
        _attempt = State(initialValue: MultipleChoiceAttempt(question))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(attempt.question.choices.enumerated()), id: \.offset) { index, choice in
                Button {
                    guard attempt.chosenIndex == nil else { return }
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
                    .background(rowFill(for: index), in: .rect(cornerRadius: 16))
                    .overlay {
                        if let colour = highlight(for: index) {
                            RoundedRectangle(cornerRadius: 16).strokeBorder(colour, lineWidth: 3)
                        }
                    }
                    // Only the other answers fade.
                    .opacity(attempt.chosenIndex == nil || highlight(for: index) != nil ? 1 : 0.5)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: attempt.chosenIndex) { _, chosen in
            guard let chosen else { return }
            // The lower of the player's answer and the right one, which the result bar could cover.
            // Waits until the bar is laid out.
            Task { show(max(chosen, attempt.question.answerIndex)) }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }

    /// Green for the right answer, red for the player's wrong one, once answered.
    private func highlight(for index: Int) -> Color? {
        guard let chosen = attempt.chosenIndex else { return nil }
        if index == attempt.question.answerIndex { return Mode.dailyColor }
        return index == chosen ? .red : nil
    }

    private func rowFill(for index: Int) -> AnyShapeStyle {
        highlight(for: index).map { AnyShapeStyle($0.opacity(0.2)) } ?? AnyShapeStyle(.quaternary)
    }

    @ViewBuilder
    private func mark(for index: Int) -> some View {
        if attempt.chosenIndex != nil {
            if index == attempt.question.answerIndex {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Mode.dailyColor)
                    .accessibilityLabel("Right answer")
            } else if index == attempt.chosenIndex {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .accessibilityLabel("Your answer")
            }
        }
    }
}
