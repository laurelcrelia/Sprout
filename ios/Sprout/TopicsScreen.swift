import PlayerProgress
import SwiftUI

/// How the player does in each topic of daily rounds and practice together, as sections of the profile list.
struct TopicsSection: View {
    let summary: TopicSummary
    var emptyText = "Play a daily round or practise and your topics will show up here."

    var body: some View {
        Section("Topics") {
            if summary.topics.isEmpty {
                Text(
                    summary.unknownTopicCount == 0
                        ? emptyText
                        : "Your topics will show up here from your next answer. Earlier answers aren't counted, because the topic wasn't saved then."
                )
                .foregroundStyle(.secondary)
            }
            ForEach(summary.topics) { entry in
                HStack(spacing: 12) {
                    TopicRing(entry: entry)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.topic.topicName)
                            .font(.headline)
                        Text("\(entry.answered) answered, \(entry.correct) right")
                            .font(.subheadline)
                        if entry.isTooEarlyToTell {
                            Text("Too early to tell")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if summary.unknownTopicCount > 0, !summary.topics.isEmpty {
                Text("Some earlier answers aren't shown, because the topic wasn't saved then.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
