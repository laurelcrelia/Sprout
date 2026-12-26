import Content
import SwiftUI

/// Shows the parts every question has, and picks the view for its type.
struct QuestionView: View {
    let question: Question
    /// Called once, with whether the answer was right.
    let onAnswer: (Bool) -> Void
    /// Shown below the choices once there is an answer.
    var story: StoryView?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Label(question.topic.capitalized, systemImage: "leaf.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Mode.dailyColor)
                    Text(question.prompt)
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    switch question.kind {
                    case .multipleChoice(let content):
                        MultipleChoiceView(content, onAnswer: onAnswer) { row in
                            withAnimation { proxy.scrollTo(row) }
                        }
                    case .mapTap(let content):
                        MapTapView(content, onAnswer: onAnswer)
                    case .putInOrder(let content):
                        PutInOrderView(content, onAnswer: onAnswer)
                    case .numberGuess(let content):
                        NumberGuessView(content, onAnswer: onAnswer)
                    }
                    story
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // Text that scrolls up fades out instead of being sliced under the bar above.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 12)
                Rectangle()
            }
            // Only fades the top: the page goes on below, to the edge of the screen.
            .ignoresSafeArea(edges: .bottom)
        }
    }
}
