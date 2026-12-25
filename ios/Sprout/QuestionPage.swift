import Content
import SwiftUI

/// A question and, once it is answered, the result with a way to move on.
struct QuestionPage: View {
    let question: Question
    /// Whether the answer was right. `nil` until there is one.
    let result: Bool?
    var nextTitle = "Next question"
    /// Sends a report about this question. `nil` where players can't report, such as practice.
    var onReport: ((QuestionReport.Reason) async throws -> Void)?
    let onAnswer: (Bool) -> Void
    let onNext: () -> Void

    var body: some View {
        QuestionView(question: question, onAnswer: onAnswer)
            .id(question.id)
            // Below the question instead of in it, so it is always in view, even on a small iPhone.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let result {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(result ? "That's right!" : "Not quite")
                                .font(.title3.bold())
                            if !result {
                                Text("The answer: \(question.answer)")
                            }
                        }
                        .accessibilityElement(children: .combine)
                        if !question.explanation.isEmpty {
                            Story(question: question, onReport: onReport)
                        }
                        Button(action: onNext) {
                            Text(nextTitle)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.bar)
                }
            }
    }
}

/// The short story behind the answer, where it comes from, and a way to say it is wrong.
private struct Story: View {
    let question: Question
    let onReport: ((QuestionReport.Reason) async throws -> Void)?
    @State private var reportState = ReportState.notSent

    private enum ReportState {
        case notSent, sent, failed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question.explanation)
            HStack {
                Link(destination: question.source.url) {
                    Label(question.source.title, systemImage: "safari")
                        .lineLimit(1)
                }
                Spacer()
                if let onReport {
                    if reportState == .sent {
                        Text("Thanks, we'll take a look")
                            .foregroundStyle(.secondary)
                    } else {
                        Menu("Report") {
                            ForEach(QuestionReport.Reason.allCases, id: \.self) { reason in
                                Button(reason.title) { send(reason, with: onReport) }
                            }
                        }
                    }
                }
            }
            .font(.footnote)
            if reportState == .failed {
                Text("The report didn't send. Check your connection and try again.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    private func send(
        _ reason: QuestionReport.Reason, with onReport: @escaping (QuestionReport.Reason) async throws -> Void
    ) {
        Task {
            do {
                try await onReport(reason)
                reportState = .sent
            } catch {
                reportState = .failed
            }
        }
    }
}

private extension QuestionReport.Reason {
    var title: String {
        switch self {
        case .wrong: "This answer is wrong"
        case .unclear: "This question is unclear"
        }
    }
}
