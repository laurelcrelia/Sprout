import Content
import SwiftUI

/// A question and, once it is answered, the result with a way to move on.
struct QuestionPage: View {
    let question: Question
    /// Whether the answer was right. `nil` until there is one.
    let result: Bool?
    var nextTitle = "Next question"
    /// Shows the credit that the licence of Open Trivia Database asks for, always in view.
    var showsCredit = false
    /// Sends a report about this question. `nil` where players can't report, such as practice questions from Open Trivia Database.
    var onReport: ((QuestionReport.Reason) async throws -> Void)?
    let onAnswer: (Bool) -> Void
    let onNext: () -> Void

    /// Not in the bar, so that a long story never covers the question or gets cut off.
    private var story: StoryView? {
        guard result != nil, !question.explanation.isEmpty else { return nil }
        return StoryView(question: question, onReport: onReport)
    }

    private var isPutInOrder: Bool {
        if case .putInOrder = question.kind { true } else { false }
    }

    var body: some View {
        // After an answer, the page only moves if the bar would cover the marked answers.
        // The story starts below them and the player scrolls to read it.
        QuestionView(question: question, onAnswer: onAnswer, story: story)
            .id(question.id)
            // Below the question instead of in it, so it is always in view, even on a small iPhone.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let result {
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(result ? "That's right!" : "Not quite",
                                  systemImage: result ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.headline)
                                .foregroundStyle(result ? Mode.dailyColor : Color.red)
                            // Put-in-order lists the right order above, so the bar stays short.
                            if (!result || question.isRightWhenClose) && !isPutInOrder {
                                Text("The answer: \(question.answer)")
                                    .font(.subheadline)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        Button(action: onNext) {
                            Text(nextTitle)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        // Blue after right and wrong alike, so it never looks like a verdict.
                        .tint(.blue)
                        .controlSize(.large)
                        if showsCredit { Credit() }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        ZStack {
                            Rectangle().fill(.bar)
                            Rectangle().fill((result ? Mode.dailyColor : Color.red).opacity(0.15))
                        }
                        .overlay(alignment: .top) {
                            Rectangle().fill(result ? Mode.dailyColor : Color.red).frame(height: 3)
                        }
                        .ignoresSafeArea()
                    }
                } else if showsCredit {
                    Credit()
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Keeps answers that scroll behind it from showing through.
                        .background(Color(.systemBackground), ignoresSafeAreaEdges: .bottom)
                }
            }
    }
}

/// The licence of Open Trivia Database asks for this.
private struct Credit: View {
    var body: some View {
        Text(
            "Questions from [Open Trivia Database](https://opentdb.com), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)"
        )
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.vertical, 4)
    }
}
