import Foundation
import WeatherFrogKit

/// What the list under the two fields offers.
struct RoadOffers: Equatable {
    struct Offer: Equatable, Identifiable {
        let end: RoadEnd
        let name: String
        /// Region and country, where the name alone may mean another place.
        let area: String?

        var id: Place.ID {
            switch end {
            case .here: Place.hereID
            case .place(let place): place.id
            }
        }

        static let here = Offer(end: .here, name: RoadEnd.here.name, area: nil)
    }

    /// The end that takes what is tapped. While no field takes words that is the destination.
    let end: RoadPageState.End
    /// "My location" stands before all others, and only for the start.
    let hasHere: Bool
    /// Towns that were found, or the places of the person.
    let places: [Offer]
    let areFound: Bool
    /// Why there are no towns.
    let sentence: LocalizedStringResource?

    /// - Parameter answer: to `words`, `nil` as long as there is none.
    init(_ state: RoadPageState, typing: RoadPageState.End?, words: String, answer: TownAnswer?) {
        end = typing ?? .to
        hasHere = typing == .from
        areFound = typing != nil && !words.trimmingCharacters(in: .whitespaces).isEmpty
        let other = state.other(than: end)
        func isFree(_ place: Place) -> Bool { other != .place(place) }
        guard areFound else {
            let shared = PlaceText.sharedNames(state.places)
            places = state.places.filter(isFree).map { place in
                let name = PlaceText.name(place)
                return Offer(
                    end: .place(place), name: name, area: shared.contains(name) ? PlaceText.area(of: place) : nil)
            }
            sentence = nil
            return
        }
        guard case .found(let hits) = answer else {
            (places, sentence) = ([], answer?.sentence)
            return
        }
        places = hits.filter { isFree($0.place) }.map { Offer(end: .place($0.place), name: $0.name, area: $0.area) }
        sentence = places.isEmpty ? "That town is already the other end of the road." : nil
    }

    /// What Return takes: a town, for whoever has typed one does not mean "My location".
    var best: RoadEnd? { areFound ? places.first?.end : nil }
}

extension RoadEnd {
    var name: String {
        switch self {
        case .here: String(localized: "My location")
        case .place(let place): PlaceText.name(place)
        }
    }
}
