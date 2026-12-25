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
                        .frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityLabel("Sprout logo")
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                Section("Today") {
                    if let today = model.overview.today {
                        RoundRow(title: "Today's round", record: today.record, day: today.day)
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
                        Label("Keep practising", systemImage: "infinity")
                    }
                    NavigationLink {
                        TopicsScreen(summary: model.topics)
                    } label: {
                        Label("Your topics", systemImage: "chart.bar")
                    }
                }
                if !model.overview.earlier.isEmpty {
                    Section("Earlier days") {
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
        .tint(.green)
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

private struct RoundRow: View {
    let title: String
    let record: RoundRecord?
    let day: Day

    var body: some View {
        NavigationLink(value: day) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var status: String {
        guard let record else { return "Not played yet" }
        return record.isFinished
            ? record.score : "\(record.answers.count) of \(record.questionCount) answered"
    }
}
