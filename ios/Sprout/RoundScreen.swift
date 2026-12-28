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
    @State private var celebrate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: record.isPerfect ? "party.popper.fill" : Mode.dailyIcon)
                    .font(.system(size: 44))
                    .foregroundStyle(Mode.dailyColor)
                    // No movement when Reduce Motion is on.
                    .symbolEffect(.bounce, options: .repeat(2), isActive: record.isPerfect && celebrate && !reduceMotion)
                    .accessibilityHidden(true)
                VStack(spacing: 4) {
                    Text("\(record.correctCount)")
                        .font(.system(size: 80, weight: .bold, design: .rounded))
                        .foregroundStyle(Mode.dailyColor)
                    Text("of \(record.questionCount) right")
                        .font(.title3.weight(.semibold))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(record.score)
                HStack(spacing: 10) {
                    ForEach(Array(record.answers.enumerated()), id: \.offset) { index, answer in
                        Image(systemName: answer.isCorrect ? "checkmark.circle.fill" : "xmark.circle")
                            .font(.title)
                            .foregroundStyle(answer.isCorrect ? Mode.dailyColor : Color.secondary)
                            .accessibilityLabel("Question \(index + 1): \(answer.isCorrect ? "right" : "not this time")")
                    }
                }
                Text(record.message)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                VStack(spacing: 4) {
                    if let first = model.firstResult, first.score != record.score {
                        Text("Your first result was \(first.score), and it stays for this day. Your profile counts your latest answers.")
                    }
                    Text(record.day == Day(.now) ? "The next round comes tomorrow." : "This round is done.")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                VStack(spacing: 12) {
                    Button {
                        isPractising = true
                    } label: {
                        Label("Practise more", systemImage: Mode.practiceIcon)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Mode.dailyColor)
                    .controlSize(.large)
                    Button {
                        Task { await model.playAgain() }
                    } label: {
                        Label("Play this round again", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Mode.dailyColor)
                    .controlSize(.large)
                }
                .padding(.top, 8)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .onAppear { celebrate = true }
        .fullScreenCover(isPresented: $isPractising) {
            PracticeScreen(model: model.practice())
        }
    }
}
