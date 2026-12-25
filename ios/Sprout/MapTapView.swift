import Content
import MapKit
import QuizRules
import SwiftUI

struct MapTapView: View {
    @State private var attempt: MapTapAttempt
    @State private var tapped: CLLocationCoordinate2D?

    private let onAnswer: (Bool) -> Void

    init(_ question: MapTap, onAnswer: @escaping (Bool) -> Void) {
        self.onAnswer = onAnswer
        _attempt = State(initialValue: MapTapAttempt(question))
    }

    private var place: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: attempt.question.latitude, longitude: attempt.question.longitude)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MapReader { proxy in
                Map {
                    if let tapped {
                        Marker("Your answer", coordinate: tapped).tint(.red)
                    }
                    if attempt.isCorrect != nil {
                        Marker(attempt.question.placeName, coordinate: place).tint(.green)
                    }
                }
                .onTapGesture { point in
                    guard attempt.isCorrect == nil, let coordinate = proxy.convert(point, from: .local)
                    else { return }
                    tapped = coordinate
                    attempt.tap(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                }
            }
            .frame(height: 380)
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityHint("Tap the map to answer")

            if let distance = attempt.distanceKm {
                Text(
                    attempt.isCorrect == true
                        ? "Right! You were \(Int(distance)) km away."
                        : "\(Int(distance)) km away. It's \(attempt.question.placeName)."
                )
                .font(.headline)
            } else {
                Text("Tap where you think it is.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }
}
