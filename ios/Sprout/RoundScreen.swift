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
                ResultView(record: record, isToday: record.day == Day(.now), model: model)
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
                QuestionPage(
                    question: question, result: play.results[question.id],
                    nextTitle: play.isLastQuestion ? "See your result" : "Next question"
                ) {
                    model.answer(correctly: $0)
                } onNext: {
                    model.moveOn()
                }
            }
        }
    }
}

private struct ResultView: View {
    let record: RoundRecord
    let isToday: Bool
    let model: RoundScreenModel
    @State private var isPractising = false

    var body: some View {
        ContentUnavailableView {
            Label("\(record.correctCount) of \(record.questionCount) right", systemImage: "leaf.fill")
        } description: {
            Text(isToday ? "A new round is ready tomorrow." : "The next round isn't ready yet.")
        } actions: {
            Button("Keep practising") { isPractising = true }
                .buttonStyle(.borderedProminent)
            if !isToday {
                Button("Look for a new round") {
                    Task { await model.load() }
                }
            }
        }
        .fullScreenCover(isPresented: $isPractising) {
            PracticeScreen(model: model.practice())
        }
    }
}
