import Content
import MapKit
import QuizRules
import SwiftUI

struct MapTapView: View {
    @State private var attempt: MapTapAttempt
    @State private var tapped: CLLocationCoordinate2D?
    /// Starts on the whole world, so the opening view gives nothing away.
    @State private var camera = MapCameraPosition.rect(.world)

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
                Map(position: $camera) {
                    if let tapped {
                        Marker("Your answer", coordinate: tapped).tint(.red)
                    }
                    if attempt.isCorrect != nil {
                        Marker(attempt.question.placeName, coordinate: place).tint(.green)
                    }
                }
                // Satellite pictures, because every other style has the names of places on it.
                .mapStyle(.imagery)
                .onTapGesture { point in
                    guard attempt.isCorrect == nil, let coordinate = proxy.convert(point, from: .local)
                    else { return }
                    tapped = coordinate
                    attempt.tap(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    withAnimation { camera = .rect(.around(coordinate, place)) }
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                }
            }
            .frame(height: 300)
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

extension MKMapRect {
    /// Both places, with room around them for their names.
    fileprivate static func around(
        _ first: CLLocationCoordinate2D, _ second: CLLocationCoordinate2D
    ) -> MKMapRect {
        let points = [MKMapPoint(first), MKMapPoint(second)]
        let both = points.map { MKMapRect(origin: $0, size: MKMapSize()) }
            .reduce(MKMapRect.null) { $0.union($1) }
        // At least about 1,000 km wide, so that the surroundings help to recognise the place.
        let margin = max(both.width, both.height) * 0.3
        let least = MKMapSize.world.width / 40
        return both.insetBy(dx: -max(margin, least), dy: -max(margin, least))
    }
}
