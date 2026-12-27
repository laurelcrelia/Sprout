import Content
import MapKit
import QuizRules
import SwiftUI

struct MapTapView: View {
    @State private var attempt: MapTapAttempt
    @State private var tapped: CLLocationCoordinate2D?
    /// Starts with the whole world, or as much of it as fits, so the opening view gives nothing away.
    @State private var camera = MapCameraPosition.region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
            span: MKCoordinateSpan(latitudeDelta: 180, longitudeDelta: 360)))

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
                // Once answered, the map lets go of touches so the page can scroll past it.
                Map(position: $camera, interactionModes: attempt.isCorrect == nil ? .all : []) {
                    // When the answer is right, the two pins would cover each other.
                    if let tapped, attempt.isCorrect != true {
                        Marker("Your answer", coordinate: tapped).tint(.red)
                    }
                    if attempt.isCorrect != nil {
                        Marker(attempt.question.placeName, coordinate: place).tint(Mode.dailyColor)
                    }
                }
                // Satellite pictures, because every other style has the names of places on it.
                .mapStyle(.imagery)
                .onTapGesture { point in
                    guard attempt.isCorrect == nil, let coordinate = proxy.convert(point, from: .local)
                    else { return }
                    tapped = coordinate
                    attempt.placePin(latitude: coordinate.latitude, longitude: coordinate.longitude)
                }
            }
            .frame(height: 300)
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityHint("Tap the map to place a pin")

            if let distance = attempt.distanceKm {
                Text(
                    attempt.isCorrect == true
                        ? "Right! You were \(Int(distance)) km away."
                        : "\(Int(distance)) km away."
                )
                .font(.headline)
            } else {
                Text(tapped == nil ? "Tap where you think it is." : "Tap somewhere else to move the pin.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button {
                    guard let tapped else { return }
                    attempt.check()
                    withAnimation { camera = .rect(.showing(place, and: tapped)) }
                    if let isCorrect = attempt.isCorrect { onAnswer(isCorrect) }
                } label: {
                    Text("Check").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Mode.dailyColor)
                .controlSize(.large)
                .disabled(!attempt.canCheck)
            }
        }
        .sensoryFeedback(trigger: attempt.isCorrect) { _, isCorrect in
            isCorrect.map { $0 ? .success : .error }
        }
    }
}

extension MKMapRect {
    /// The right place and the player's answer, with room around them for their names.
    /// Only the right place if the map can't zoom out far enough to show both.
    fileprivate static func showing(
        _ place: CLLocationCoordinate2D, and answer: CLLocationCoordinate2D
    ) -> MKMapRect {
        let right = MKMapRect(origin: MKMapPoint(place), size: MKMapSize())
        let both = right.union(MKMapRect(origin: MKMapPoint(answer), size: MKMapSize()))
        let widest = MKMapSize.world.width / 4
        let shown = max(both.width, both.height) > widest ? right : both
        // At least about 1,000 km on each side, so that the surroundings help to recognise the place.
        let margin = max(max(shown.width, shown.height) * 0.3, MKMapSize.world.width / 40)
        return shown.insetBy(dx: -margin, dy: -margin)
    }
}
