import Content
import PlayerProgress
import QuizRules
import SwiftUI

struct RoundScreen: View {
    let model: RoundScreenModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                ProgressView("Finding today's questions…")
            case .playing(let play):
                PlayingView(play: play, model: model)
            case .finished(let record):
                ResultView(record: record, isToday: record.day == Day(.now)) {
                    await model.load()
                }
            case .notReady:
                ContentUnavailableView {
                    Label("No questions yet", systemImage: "leaf")
                } description: {
                    Text("The first round is still being written.")
                } actions: {
                    TryAgainButton { await model.load() }
                }
            case .failed:
                ContentUnavailableView {
                    Label("Can't reach Sprout", systemImage: "wifi.slash")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    TryAgainButton { await model.load() }
                }
            }
        }
        .tint(.green)
        .task { await model.load() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.refresh() }
            }
        }
    }
}

private struct PlayingView: View {
    let play: RoundPlay
    let model: RoundScreenModel

    var body: some View {
        if let question = play.current {
            VStack(spacing: 0) {
                ProgressView(value: Double(play.results.count), total: Double(play.round.questions.count)) {
                    Text("Question \(play.position) of \(play.round.questions.count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding([.horizontal, .top], 24)
                QuestionView(question: question) { model.answer(correctly: $0) }
                    .id(question.id)
            }
            .safeAreaInset(edge: .bottom) {
                if play.isCurrentAnswered {
                    Button {
                        model.moveOn()
                    } label: {
                        Text(play.isLastQuestion ? "See your result" : "Next question")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(24)
                }
            }
        }
    }
}

private struct ResultView: View {
    let record: RoundRecord
    let isToday: Bool
    let loadNext: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label("\(record.correctCount) of \(record.questionCount) right", systemImage: "leaf.fill")
        } description: {
            Text(isToday ? "A new round is ready tomorrow." : "The next round isn't ready yet.")
        } actions: {
            if !isToday {
                TryAgainButton(action: loadNext)
            }
        }
    }
}

private struct TryAgainButton: View {
    let action: () async -> Void

    var body: some View {
        Button("Try again") {
            Task { await action() }
        }
        .buttonStyle(.borderedProminent)
    }
}
