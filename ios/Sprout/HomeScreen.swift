import Content
import PlayerProgress
import SwiftUI

struct HomeScreen: View {
    let model: HomeScreenModel
    @State private var isPractising = false
    /// The round that is open, if any.
    @State private var path: [Day] = []
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if model.couldNotLoad {
                    Section {
                        Label("Can't reach Sprout. Check your connection.", systemImage: "wifi.slash")
                        Button("Try again") {
                            Task { await model.load() }
                        }
                    }
                }
                Section {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityLabel("Sprout logo")
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                Section("Today") {
                    if let today = model.overview.today {
                        TodayCard(record: today.record) { path = [today.day] }
                    } else if model.isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else if !model.couldNotLoad {
                        Text("Today's round isn't ready yet.")
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        isPractising = true
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Practise", systemImage: Mode.practiceIcon)
                                .foregroundStyle(Mode.practiceColor)
                            Text(Mode.practiceNote)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("Practise")
                    .accessibilityHint(Mode.practiceNote)
                    NavigationLink {
                        ProfileScreen(profile: model.profile, topics: model.topics)
                    } label: {
                        Label("Your profile", systemImage: "person.crop.circle")
                    }
                }
                if !model.overview.earlier.isEmpty || model.overview.today != nil {
                    Section("Calendar") {
                        EarlierDaysCalendar(overview: model.overview, today: Day(.now)) {
                            path = [$0]
                        }
                    }
                }
            }
            .navigationTitle("Sprout")
            .navigationDestination(for: Day.self) { day in
                RoundDestination(model: model.round(for: day))
            }
            .refreshable { await model.load() }
            .onAppear { model.showProgress() }
        }
        .tint(Mode.dailyColor)
        .fullScreenCover(isPresented: $isPractising) {
            PracticeScreen(model: model.practice())
        }
        .task { await model.load() }
        .onChange(of: scenePhase) { _, phase in
            // A new day may have started since the player was last here.
            if phase == .active {
                Task { await model.load() }
            }
        }
    }
}

/// Keeps one model for as long as the round is open.
private struct RoundDestination: View {
    @State var model: RoundScreenModel

    var body: some View {
        RoundScreen(model: model)
    }
}

/// Today's round: bold with a button until it is finished, then calm with the score.
private struct TodayCard: View {
    let record: RoundRecord?
    let open: () -> Void

    private var isFinished: Bool { record?.isFinished ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Today's round", systemImage: Mode.dailyIcon)
                .font(isFinished ? .headline : .title2.bold())
                .foregroundStyle(isFinished ? Color.primary : Color.white)
            Text(status)
                .font(.subheadline)
                .foregroundStyle(isFinished ? Color.secondary : Color.white.opacity(0.9))
            if isFinished {
                Button("See your result", action: open)
                    .buttonStyle(.bordered)
            } else {
                Button(action: open) {
                    Text(record == nil ? "Play today's round" : "Continue today's round")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(Mode.dailyColor)
                .controlSize(.large)
            }
        }
        .padding(.vertical, 6)
        .listRowBackground(isFinished ? nil : Mode.dailyColor)
    }

    private var status: String {
        guard let record else { return "Not played yet" }
        return record.isFinished
            ? record.score : "\(record.answers.count) of \(record.questionCount) answered"
    }
}
