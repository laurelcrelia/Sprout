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
                    } else if !model.topicsLoaded {
                        ProgressView("Finding topics…")
                    } else {
                        PracticeChoiceList(model: model)
                    }
                } else if let question = model.play.current {
                    VStack(spacing: 0) {
                        Label("Practice · doesn't change your daily result", systemImage: Mode.practiceIcon)
                            .font(.footnote.bold())
                            .foregroundStyle(Mode.practiceColor)
                            .padding(.top, 8)
                        if let few = model.fewMatches {
                            Text("Only \(few) \(few == 1 ? "question matches" : "questions match") your choice so far, so you will see \(few == 1 ? "it" : "them") again.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                                .padding(.top, 4)
                        }
                        QuestionPage(question: question, result: model.play.currentResult) {
                            model.answer(correctly: $0)
                        } onNext: {
                            Task { await model.moveOn() }
                        }
                        if question.isFromOpenTriviaDatabase { Credit() }
                    }
                } else if model.noMatches {
                    ContentUnavailableView {
                        Label("No questions for your choice yet", systemImage: "questionmark.circle")
                    } description: {
                        Text("Try another level or other topics. More questions are added every day.")
                    } actions: {
                        Button("Change your choice") { model.changeChoice() }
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
                if !model.isChoosing && model.topicsLoaded {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Change") { model.changeChoice() }
                            .accessibilityLabel("Change topics and level")
                    }
                }
            }
        }
        .tint(Mode.dailyColor)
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
        if model.isChoosing { return model.offeredTopics.isEmpty ? "Choose a level" : "Choose what to practise" }
        if model.noMatches { return "Practice" }
        return play.answeredCount == 0 ? "Practice" : "\(play.correctCount) of \(play.answeredCount) right"
    }
}

private struct PracticeChoiceList: View {
    let model: PracticeScreenModel

    var body: some View {
        List {
            Section("Level") {
                ForEach(PracticeLevel.allCases, id: \.self) { level in
                    Button {
                        model.choose(level)
                    } label: {
                        row(level.name, isChosen: model.chosenLevel == level)
                    }
                }
            }
            if !model.offeredTopics.isEmpty {
                Section("Topics") {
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
                Image(systemName: "checkmark").foregroundStyle(Mode.dailyColor)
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
