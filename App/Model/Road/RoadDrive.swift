import Foundation
import WeatherFrogKit

/// One end of a drive, as a person chooses it.
enum RoadEnd: Sendable, Hashable {
    /// Wherever one is when the road is looked for.
    case here
    case place(Place)
}

/// How far the search for a road has come.
enum RoadSearch: Sendable, Equatable {
    /// Nothing is looked for: an end is missing, or the drive that is there is the answer.
    case resting
    /// "My location" has no position yet, and the system may be asking.
    case locating
    case noLocation(LocationFailure)
    case finding
    case failed(RoadError)
}

/// All that the page tells of a drive, in plain values. `RoadModel` makes it, pictures and tests make their own.
/// It holds a road of the map service, so it is kept in memory only.
struct RoadDrive: Sendable, Hashable {
    /// What is known of the weather at a stop, for the time one gets there.
    enum Weather: Sendable, Hashable {
        case known(RoadReading)
        /// Asked for now, for the first time or because the last answer has run out.
        case onItsWay
        /// One gets there after the last hour of the forecast.
        case tooFar
        case failed(ForecastError)
    }

    struct Stop: Sendable, Hashable, Identifiable {
        let stop: RoadStop
        let arrival: Date
        let weather: Weather

        var id: RoadStop.ID { stop.id }
        var reading: RoadReading? { if case .known(let reading) = weather { reading } else { nil } }
    }

    let from, to: Place
    let trip: RoadTrip
    /// In the order of the road, both ends among them.
    let stops: [Stop]
    /// The stop that is read.
    let read: RoadStop.ID
    /// Not before every stop has an answer, and none when nothing bad is known but a stop has no weather.
    let summary: RoadSummary?
    let warnings: [RoadWarning]
    /// Warnings have run out and are asked for again. The page keeps their row meanwhile, or it would go and come.
    var isRenewingWarnings = false
    /// From now to the last time at which one still arrives within the hours of the forecast.
    let leaving: ClosedRange<Date>
}
