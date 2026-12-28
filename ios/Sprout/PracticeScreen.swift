import Content
import PlayerProgress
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
                        // Only with the first question. Stays until the next one, so nothing moves on answering.
                        if let few = model.fewMatches, isFirstQuestion {
                            Text("Only \(few) \(few == 1 ? "question matches" : "questions match") your choice so far.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                                .padding(.top, 4)
                        }
                        QuestionPage(
                            question: question, result: model.play.currentResult,
                            showsCredit: question.isFromOpenTriviaDatabase,
                            // Questions from Open Trivia Database aren't Sprout's to correct.
                            onReport: question.isFromOpenTriviaDatabase
                                ? nil : { try await model.report(question, reason: $0) }
                        ) {
                            model.answer(correctly: $0)
                        } onNext: {
                            Task { await model.moveOn() }
                        }
                    }
                } else if model.hadEverything {
                    ContentUnavailableView {
                        Label("You've had every question", systemImage: "checkmark.circle")
                    } description: {
                        Text("That's all there is for your choice so far. Choose other topics or another level, or start over with the same ones. More questions are added every day.")
                    } actions: {
                        Button("Change your choice") { model.changeChoice() }
                        Button("Start over") { Task { await model.startOver() } }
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
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                    }
                    .accessibilityLabel("Back to start")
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

    private var isFirstQuestion: Bool {
        model.play.answeredCount == (model.play.currentResult == nil ? 0 : 1)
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
                            row(topic.topicName, isChosen: model.chosenTopics.contains(topic))
                        }
                    }
                }
            }
            Section {} footer: {
                // Said once, here, so the questions themselves have more room.
                Text(Mode.practiceNote)
            }
        }
        // Always in view, so the list never has to be scrolled past.
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await model.startPractising() }
            } label: {
                Text(PracticeChoice.startLabel(topicCount: model.chosenTopics.count))
                    .bold()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
            .background(.bar)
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
