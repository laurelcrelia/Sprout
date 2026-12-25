import Content
import SwiftUI

/// A question and, once it is answered, the result with a way to move on.
struct QuestionPage: View {
    let question: Question
    /// Whether the answer was right. `nil` until there is one.
    let result: Bool?
    var nextTitle = "Next question"
    let onAnswer: (Bool) -> Void
    let onNext: () -> Void

    var body: some View {
        QuestionView(question: question, onAnswer: onAnswer)
            .id(question.id)
            // Below the question instead of in it, so it is always in view, even on a small iPhone.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let result {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(result ? "That's right!" : "Not quite")
                                .font(.title3.bold())
                            if !result {
                                Text("The answer: \(question.answer)")
                            }
                        }
                        .accessibilityElement(children: .combine)
                        Button(action: onNext) {
                            Text(nextTitle)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.bar)
                }
            }
    }
}
