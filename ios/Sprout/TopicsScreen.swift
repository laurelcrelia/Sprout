import PlayerProgress
import SwiftUI

/// How the player does in each topic of the daily rounds.
struct TopicsScreen: View {
    let summary: TopicSummary

    var body: some View {
        List {
            if summary.topics.isEmpty {
                Text(
                    summary.unknownTopicCount == 0
                        ? "Play a daily round and your topics will show up here."
                        : "Your topics will show up here from your next daily round. Earlier answers aren't counted, because the topic wasn't saved then."
                )
                .foregroundStyle(.secondary)
            }
            ForEach(summary.topics) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.topic.capitalized)
                        .font(.headline)
                    Text("\(entry.answered) answered, \(entry.correct) right")
                        .font(.subheadline)
                    if entry.isTooEarlyToTell {
                        Text("Too early to tell")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if summary.unknownTopicCount > 0, !summary.topics.isEmpty {
                Section {
                    Text("Some earlier answers aren't shown, because the topic wasn't saved then.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Your topics")
    }
}
