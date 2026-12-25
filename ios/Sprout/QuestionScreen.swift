import Content
import SwiftUI

struct QuestionScreen: View {
    let model: QuestionScreenModel

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                ProgressView("Finding a question…")
            case .loaded(let question):
                QuestionView(question: question)
                    .id(question.id)
            case .failed:
                ContentUnavailableView {
                    Label("Can't reach Sprout", systemImage: "wifi.slash")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    Button("Try again") {
                        Task { await model.load() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .tint(.green)
        .task { await model.load() }
    }
}

/// Shows the parts every question has, and picks the view for its type.
private struct QuestionView: View {
    let question: Question

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Label(question.topic.capitalized, systemImage: "leaf.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                Text(question.prompt)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                switch question.kind {
                case .multipleChoice(let content):
                    MultipleChoiceView(content)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
