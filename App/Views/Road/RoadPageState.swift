import Foundation
import WeatherFrogKit

/// All that the page "Weather on the road" shows, in plain values. The model and the window make it, pictures and tests
/// make their own.
struct RoadPageState: Sendable, Equatable {
    /// The two ends, in the order of their fields.
    enum End: Sendable, Hashable, CaseIterable {
        case from, to
    }

    /// An end on the map.
    struct Spot: Sendable, Hashable {
        let end: RoadEnd
        let coordinate: Coordinate
    }

    /// What lies on the sheet.
    enum Content: Sendable, Hashable {
        /// The two fields and the places of the person.
        case ends
        /// The road is being looked for, or could not be found.
        case search
        case drive
    }

    var search: RoadSearch = .resting
    /// What is chosen now. The ends of the road that is there are in `drive`.
    var from: RoadEnd? = .here
    var to: RoadEnd?
    var drive: RoadDrive?
    /// Where the person is, if that is known, and the places of their list without it.
    var here: Place?
    var places: [Place] = []
    var now: Date
    /// Where the sheet is asked to rest. From there a finger moves it, and the page keeps that itself.
    var rest: RoadStage.Rest = .start

    /// The field that is open when the page is asked to rest with one.
    var field: End? { rest == .typing ? from == nil ? .from : .to : nil }

    /// Where the sheet goes when a field opens or closes. Whoever chose an end there may have been sent to the road
    /// with it.
    func rest(typing: End?) -> RoadStage.Rest {
        if typing != nil { .typing } else if rest == .typing { .start } else { rest }
    }

    func chosen(_ end: End) -> RoadEnd? { end == .from ? from : to }
    func other(than end: End) -> RoadEnd? { chosen(end == .from ? .to : .from) }

    /// Both ends and where they are, once that is known.
    var ends: [Spot] {
        let spots = [from, to].compactMap { end in
            let place = switch end {
            case .here: here?.coordinate
            case .place(let place): place.coordinate
            case nil: Coordinate?.none
            }
            return end.flatMap { end in place.map { Spot(end: end, coordinate: $0) } }
        }
        return spots.count == 2 ? spots : []
    }

    func content(at rest: RoadStage.Rest) -> Content {
        switch rest {
        case .start, .typing: .ends
        case .low, .up: search != .resting ? .search : drive == nil ? .ends : .drive
        }
    }

    /// The road of the drive that is shown, once there is an answer for each of its stops.
    var answeredRoad: Road? {
        guard search == .resting, let drive, drive.stops.allSatisfy({ $0.weather != .onItsWay }) else { return nil }
        return drive.trip.road
    }

    /// Where the sheet stands for it: without a road, and none looked for, there is only the choice of the ends.
    func stand(at rest: RoadStage.Rest) -> RoadStage.Rest {
        rest != .typing && content(at: rest) == .ends ? .start : rest
    }

    /// The row that a voice goes to once a field has closed: the end that is still missing, or the row of the field
    /// when nothing was chosen in it.
    static func row(after field: End, was before: RoadEnd?, from: RoadEnd?, to: RoadEnd?) -> End {
        guard (field == .from ? from : to) != before else { return field }
        return from == nil ? .from : to == nil ? .to : field
    }
}
