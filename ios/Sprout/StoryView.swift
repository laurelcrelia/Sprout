import Content
import SwiftUI

/// The short story behind the answer, where it comes from, and a way to say it is wrong.
struct StoryView: View {
    static let scrollID = "story"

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
