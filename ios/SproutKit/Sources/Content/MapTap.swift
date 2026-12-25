import Foundation

/// "Tap the place" question. The answer is a spot on the map and how close counts as right.
public struct MapTap: Equatable, Sendable {
    public let placeName: String
    public let latitude: Double
    public let longitude: Double
    public let toleranceKm: Double

    public var answer: String { placeName }

    /// Straight-line distance over the Earth's surface, in kilometres.
    public func distanceKm(latitude otherLatitude: Double, longitude otherLongitude: Double) -> Double {
        let radians = Double.pi / 180
        let dLat = (otherLatitude - latitude) * radians
        let dLon = (otherLongitude - longitude) * radians
        let a =
            sin(dLat / 2) * sin(dLat / 2)
            + cos(latitude * radians) * cos(otherLatitude * radians) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * 6371 * asin(min(1, sqrt(a)))
    }
}

extension MapTap: Decodable {
    private enum CodingKeys: CodingKey {
        case placeName, latitude, longitude, toleranceKm
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        placeName = try container.decode(String.self, forKey: .placeName)
        latitude = try container.decode(Double.self, forKey: .latitude)
        longitude = try container.decode(Double.self, forKey: .longitude)
        toleranceKm = try container.decode(Double.self, forKey: .toleranceKm)
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw DecodingError.dataCorruptedError(
                forKey: .latitude, in: container, debugDescription: "Not a place on Earth")
        }
        guard toleranceKm > 0 else {
            throw DecodingError.dataCorruptedError(
                forKey: .toleranceKm, in: container, debugDescription: "Tolerance must be positive")
        }
    }
}
