import PlayerProgress
import SwiftUI

/// How the player is doing: the overall score and each topic. Everything comes from the phone.
struct ProfileScreen: View {
    let profile: ProfileSummary
    let topics: TopicSummary

    var body: some View {
        List {
            Section("Daily rounds") {
                if profile.hasPlayed {
                    LabeledContent("Rounds finished", value: "\(profile.finishedRounds)")
                    LabeledContent("Questions right", value: "\(profile.correct) of \(profile.answered)")
                } else {
                    Text("Finish a daily round and your score will show up here.")
                        .foregroundStyle(.secondary)
                }
            }
            TopicsSection(summary: topics)
        }
        .navigationTitle("Your profile")
    }
}
