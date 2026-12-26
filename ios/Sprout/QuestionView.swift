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
                    MultipleChoiceView(content, onAnswer: onAnswer)
                case .mapTap(let content):
                    MapTapView(content, onAnswer: onAnswer)
                case .putInOrder(let content):
                    PutInOrderView(content, onAnswer: onAnswer)
                case .numberGuess(let content):
                    NumberGuessView(content, onAnswer: onAnswer)
                }
                story.id(StoryView.scrollID)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
