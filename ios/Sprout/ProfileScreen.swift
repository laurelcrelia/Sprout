import PlayerProgress
import SwiftUI

/// How the player is doing: the overall score and each topic. Everything comes from the phone.
struct ProfileScreen: View {
    let profile: ProfileSummary
    let topics: TopicSummary

    var body: some View {
        List {
            Section("Daily rounds and practice") {
                if profile.hasPlayed {
                    LabeledContent("Questions right", value: "\(profile.correct) of \(profile.answered)")
                } else {
                    Text("Play a daily round or practise and your score will show up here.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Daily rounds only") {
                LabeledContent("Rounds finished", value: "\(profile.finishedRounds)")
            }
            TopicsSection(summary: topics)
        }
        .navigationTitle("Your profile")
    }
}
