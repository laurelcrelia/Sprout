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
                if model.isChoosing {
                    if model.couldNotLoad {
                        unavailable("Can't get the topics") { await model.start() }
                    } else if model.offeredTopics.isEmpty {
                        ProgressView("Finding topics…")
                    } else {
                        TopicChoice(model: model)
                    }
                } else if let question = model.play.current {
                    VStack(spacing: 0) {
                        Label("Practice · doesn't change your daily result", systemImage: Mode.practiceIcon)
                            .font(.footnote.bold())
                            .foregroundStyle(Mode.practiceColor)
                            .padding(.top, 8)
                        QuestionPage(question: question, result: model.play.currentResult) {
                            model.answer(correctly: $0)
                        } onNext: {
                            Task { await model.moveOn() }
                        }
                        Credit()
                    }
                } else if model.couldNotLoad {
                    unavailable("Can't get more questions") { await model.loadIfNeeded() }
                } else {
                    ProgressView("Finding questions…")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back to start") { dismiss() }
                }
                if !model.isChoosing && !model.offeredTopics.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Topics") { model.changeTopics() }
                    }
                }
            }
        }
        .tint(.green)
        .task { await model.start() }
    }

    private func unavailable(
        _ title: String, tryAgain: @escaping @MainActor () async -> Void
    ) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "wifi.slash")
        } description: {
            Text("Check your connection and try again.")
        } actions: {
            TryAgainButton(action: tryAgain)
        }
    }

    private var title: String {
        let play = model.play
        if model.isChoosing { return "Choose topics" }
        return play.answeredCount == 0 ? "Practice" : "\(play.correctCount) of \(play.answeredCount) right"
    }
}

private struct TopicChoice: View {
    let model: PracticeScreenModel

    var body: some View {
        List {
            Section {
                Button {
                    model.chooseEverything()
                } label: {
                    row("Everything", isChosen: model.chosenTopics.isEmpty)
                }
                ForEach(model.offeredTopics, id: \.self) { topic in
                    Button {
                        model.toggle(topic)
                    } label: {
                        row(topic.capitalized, isChosen: model.chosenTopics.contains(topic))
                    }
                }
            }
            Section {
                Button("Start practising") {
                    Task { await model.startPractising() }
                }
                .frame(maxWidth: .infinity)
                .bold()
            }
        }
    }

    private func row(_ name: String, isChosen: Bool) -> some View {
        HStack {
            Text(name).foregroundStyle(Color.primary)
            Spacer()
            if isChosen {
                Image(systemName: "checkmark").foregroundStyle(.green)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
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
