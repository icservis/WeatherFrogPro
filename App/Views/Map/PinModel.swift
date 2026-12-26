import Foundation
import Observation
import WeatherFrogKit

/// The pin on the map: the point that was marked, the place it makes, and the name a person gives it.
/// Only what was tapped is kept, and nothing is looked up with MapKit.
@MainActor @Observable
final class PinModel {
    enum Step: Hashable {
        /// Nothing is marked yet.
        case empty
        /// The nearest town is still looked up.
        case finding
        case set(Place)
        /// In the list of pinned places.
        case kept(Place)
    }

    private(set) var marked: Coordinate?
    private var place: Place?
    /// As it is typed.
    var name = ""

    @ObservationIgnored private let places: PlacesModel
    @ObservationIgnored private let towns: TownList?

    init(places: PlacesModel, towns: TownList?) {
        self.places = places
        self.towns = towns
    }

    var step: Step {
        guard marked != nil else { return .empty }
        guard let place else { return .finding }
        return isKept ? .kept(place) : .set(place)
    }

    /// Whether the pin is one of the places in the list, which it must not stand on twice.
    func isPin(_ place: Place) -> Bool { place.id == self.place?.id }

    /// Call `describe()` after it.
    func mark(latitude: Double, longitude: Double) {
        // A map that went around the world counts on past 180 degrees.
        guard let point = Coordinate(latitude: latitude, longitude: longitude.remainder(dividingBy: 360)),
              point != marked
        else { return }
        // A name given to a pin that was kept stays with that one.
        if isKept {
            keepName()
            name = ""
        }
        // At once, so that the name of the last pin does not stand under this one.
        place = nil
        marked = point
    }

    /// Finds the town that the marked point is near.
    func describe() async {
        guard let point = marked, place == nil else { return }
        let near = try? await towns?.nearestTown(latitude: point.latitude, longitude: point.longitude)
        guard point == marked, place == nil else { return }
        place = Place(kind: .pin(id: UUID(), name: nil, near: near), coordinate: point)
    }

    func pin() {
        if let named { places.pin(named) }
    }

    /// A name typed after pinning belongs to the pin too.
    func keepName() {
        guard isKept, case .pin(let id, _, _) = place?.kind else { return }
        places.rename(pin: id, to: name)
    }

    /// The place with the name that was typed, to open its weather.
    var named: Place? {
        guard let place, case .pin(let id, _, let near) = place.kind else { return nil }
        return Place(kind: .pin(id: id, name: Place.ownName(name), near: near), coordinate: place.coordinate)
    }

    private var isKept: Bool { places.book.pinned.contains(where: isPin) }
}
