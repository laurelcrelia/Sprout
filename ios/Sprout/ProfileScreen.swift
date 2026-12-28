import PlayerProgress
import SwiftUI

/// How the player is doing: the overall score and each topic. Everything comes from the phone.
struct ProfileScreen: View {
    let profile: ProfileSummary
    let topics: TopicSummary

    var body: some View {
        List {
            Section {
                if profile.hasPlayed {
                    LabeledContent("Questions right", value: "\(profile.correct) of \(profile.answered)")
                } else {
                    Text("Play a daily round or practise and your score will show up here.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Daily rounds and practice")
            } footer: {
                if profile.hasPlayed {
                    Text("Each question counts once, by your latest answer. Play again to improve your score.")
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
