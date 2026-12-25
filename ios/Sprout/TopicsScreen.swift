import PlayerProgress
import SwiftUI

/// How the player does in each topic of the daily rounds.
struct TopicsScreen: View {
    let summary: TopicSummary

    var body: some View {
        List {
            if summary.topics.isEmpty {
                Text("Play a daily round and your topics will show up here.")
                    .foregroundStyle(.secondary)
            }
            ForEach(summary.topics) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.topic)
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
            if summary.unknownTopicCount > 0 {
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
