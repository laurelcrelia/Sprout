import PlayerProgress
import SwiftUI

extension ProfileView {
    /// The name in the menu and in the headings.
    var title: String {
        switch self {
        case .all: "All"
        case .daily: "Daily"
        case .practice: "Practice"
        }
    }

    /// Shown when nothing has been answered in this view yet.
    var emptyScoreText: String {
        switch self {
        case .all: "Play a daily round or practise and your score will show up here."
        case .daily: "Play a daily round and your score will show up here."
        case .practice: "Practise and your score will show up here."
        }
    }

    var emptyTopicsText: String {
        switch self {
        case .all: "Play a daily round or practise and your topics will show up here."
        case .daily: "Play a daily round and your topics will show up here."
        case .practice: "Practise and your topics will show up here."
        }
    }
}

/// How the player is doing: the overall score and each topic. Everything comes from the phone.
struct ProfileScreen: View {
    let model: HomeScreenModel
    @State private var view: ProfileView = .all

    var body: some View {
        let profile = model.profile(for: view)
        List {
            Section {
                Picker("Show", selection: $view) {
                    ForEach(ProfileView.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
            Section {
                if profile.hasPlayed {
                    LabeledContent("Questions right", value: "\(profile.correct) of \(profile.answered)")
                } else {
                    Text(view.emptyScoreText)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text(view.title)
            } footer: {
                if profile.hasPlayed {
                    Text("Each question counts once, by your latest answer. Play again to improve your score.")
                }
            }
            if view != .practice {
                Section("Daily rounds only") {
                    LabeledContent("Rounds finished", value: "\(profile.finishedRounds)")
                }
            }
            TopicsSection(summary: model.topics(for: view), emptyText: view.emptyTopicsText)
        }
        .navigationTitle("Your profile")
    }
}
