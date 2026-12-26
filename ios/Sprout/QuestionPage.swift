import Content
import SwiftUI

/// A question and, once it is answered, the result with a way to move on.
struct QuestionPage: View {
    let question: Question
    /// Whether the answer was right. `nil` until there is one.
    let result: Bool?
    var nextTitle = "Next question"
    /// Sends a report about this question. `nil` where players can't report, such as practice.
    var onReport: ((QuestionReport.Reason) async throws -> Void)?
    let onAnswer: (Bool) -> Void
    let onNext: () -> Void

    /// Not in the bar, so that a long story never covers the question or gets cut off.
    private var story: StoryView? {
        guard result != nil, !question.explanation.isEmpty else { return nil }
        return StoryView(question: question, onReport: onReport)
    }

    var body: some View {
        ScrollViewReader { proxy in
            QuestionView(question: question, onAnswer: onAnswer, story: story)
                .id(question.id)
                .onChange(of: result) {
                    guard story != nil else { return }
                    // Waits until the story and the bar below are laid out.
                    Task { withAnimation { proxy.scrollTo(StoryView.scrollID, anchor: .top) } }
                }
        }
        // Below the question instead of in it, so it is always in view, even on a small iPhone.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let result {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(result ? "That's right!" : "Not quite",
                              systemImage: result ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.title3.bold())
                            .foregroundStyle(result ? Mode.dailyColor : Color.red)
                        if !result {
                            Text("The answer: \(question.answer)")
                        }
                        if result, question.isRightWhenClose {
                            Text("The answer: \(question.answer)")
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
                }
                .padding(24)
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
            }
        }
    }
}
