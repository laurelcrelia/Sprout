import Content
import QuizRules
import SwiftUI

struct PracticeScreen: View {
    @State private var model: PracticeScreenModel
    @Environment(\.dismiss) private var dismiss

    init(model: PracticeScreenModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let question = model.play.current {
                    VStack(spacing: 0) {
                        QuestionPage(question: question, result: model.play.currentResult) {
                            model.answer(correctly: $0)
                        } onNext: {
                            Task { await model.moveOn() }
                        }
                        Credit()
                    }
                } else if model.couldNotLoad {
                    ContentUnavailableView {
                        Label("Can't get more questions", systemImage: "wifi.slash")
                    } description: {
                        Text("Check your connection and try again.")
                    } actions: {
                        TryAgainButton { await model.loadIfNeeded() }
                    }
                } else {
                    ProgressView("Finding questions…")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(.green)
        .task { await model.loadIfNeeded() }
    }

    private var title: String {
        let play = model.play
        return play.answeredCount == 0 ? "Practice" : "\(play.correctCount) of \(play.answeredCount) right"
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
        .padding(.vertical, 8)
    }
}
