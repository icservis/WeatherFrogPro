import Foundation
import WeatherFrogKit

/// The places of this build. Fixed, so no location permission is needed.
enum Place: String, CaseIterable, Identifiable {
    case prague, oslo, longyearbyen, sydney

    var id: Self { self }

    var name: LocalizedStringResource {
        switch self {
        case .prague: "Prague"
        case .oslo: "Oslo"
        case .longyearbyen: "Longyearbyen"
        case .sydney: "Sydney"
        }
    }

    var coordinate: Coordinate? {
        switch self {
        case .prague: Coordinate(latitude: 50.09, longitude: 14.42)
        case .oslo: Coordinate(latitude: 59.91, longitude: 10.75)
        case .longyearbyen: Coordinate(latitude: 78.22, longitude: 15.64)
        case .sydney: Coordinate(latitude: -33.87, longitude: 151.21)
        }
    }

    /// All times of a place are shown in its own zone.
    var timeZone: TimeZone {
        let identifier = switch self {
        case .prague: "Europe/Prague"
        case .oslo: "Europe/Oslo"
        case .longyearbyen: "Arctic/Longyearbyen"
        case .sydney: "Australia/Sydney"
        }
        return TimeZone(identifier: identifier) ?? .gmt
    }
}
