import Content
import PlayerProgress
import QuizRules
import SwiftUI

struct RoundScreen: View {
    let model: RoundScreenModel

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                ProgressView("Finding the questions…")
            case .playing(let play):
                PlayingView(play: play, model: model)
            case .finished(let record):
                ResultView(record: record, model: model)
            case .notReady:
                ContentUnavailableView {
                    Label("No questions for this day", systemImage: "leaf")
                } description: {
                    Text("Try again later, or play another day.")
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
        .navigationTitle(model.day.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.loadFirstTime() }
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
                    nextTitle: play.isLastQuestion ? "See your result" : "Next question",
                    onReport: { try await model.report(question, reason: $0) }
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
    let model: RoundScreenModel
    @State private var isPractising = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView {
            Label(record.score, systemImage: Mode.dailyIcon)
                .foregroundStyle(Mode.dailyColor)
        } description: {
            if let first = model.firstResult {
                Text("Your first result was \(first.score), and it stays.")
            }
            if record.day == Day(.now) {
                Text("Today's round is done. The next one comes tomorrow.")
            } else {
                Text("This round is done.")
            }
        } actions: {
            Button {
                Task { await model.playAgain() }
            } label: {
                Label("Play this round again", systemImage: Mode.dailyIcon)
            }
            .buttonStyle(.borderedProminent)
            .tint(Mode.dailyColor)
            VStack(spacing: 4) {
                Button {
                    isPractising = true
                } label: {
                    Label("Practise with other questions", systemImage: Mode.practiceIcon)
                }
                .buttonStyle(.bordered)
                .tint(Mode.practiceColor)
                Text(Mode.practiceNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Back to start") { dismiss() }
        }
        .fullScreenCover(isPresented: $isPractising) {
            PracticeScreen(model: model.practice())
        }
    }
}
