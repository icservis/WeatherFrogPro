import Foundation
import WeatherFrogKit

/// The official warnings of a drive, the most severe first, and the names of the places each is given for.
struct RoadWarningList: Equatable {
    let warnings: [OfficialWarning]
    let places: [OfficialWarning: String]

    /// - Returns: `nil` when there are none.
    init?(_ drive: RoadDrive) {
        guard !drive.warnings.isEmpty else { return nil }
        warnings = drive.warnings.map(\.warning).bySeverity
        var places: [OfficialWarning: String] = [:]
        for warning in drive.warnings {
            let stops = drive.trip.stops.filter { warning.stops.contains($0.id) }
            places[warning.warning] = stops.map(drive.name(of:)).formatted(.list(type: .and))
        }
        self.places = places
    }
}
