import PlayerProgress
import SwiftUI

/// A circle that fills with the share of answers a player got right in one topic.
/// With only a few answers the ring is dashed and faded, so one lucky answer doesn't look like a full score.
/// Made to be reused, for example on the profile.
struct TopicRing: View {
    let answered: Int
    let correct: Int
    let isTooEarlyToTell: Bool

    init(entry: TopicSummary.Entry) {
        answered = entry.answered
        correct = entry.correct
        isTooEarlyToTell = entry.isTooEarlyToTell
    }

    private var share: Double {
        answered > 0 ? Double(correct) / Double(answered) : 0
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.25), lineWidth: 6)
            Circle()
                .trim(from: 0, to: share)
                .stroke(
                    Color.accentColor,
                    style: StrokeStyle(
                        lineWidth: 6,
                        lineCap: isTooEarlyToTell ? .butt : .round,
                        dash: isTooEarlyToTell ? [3, 3] : []
                    )
                )
                .rotationEffect(.degrees(-90))
                .opacity(isTooEarlyToTell ? 0.6 : 1)
            Text(isTooEarlyToTell ? "?" : "\(Int((share * 100).rounded()))%")
                .font(.caption.bold())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(8)
        }
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
    }
}
