import Foundation
import WeatherFrogKit

/// What the low sheet says under a search.
enum TownAnswer: Equatable {
    /// The best comes first here, and stands lowest, next to the field.
    case found([TownHit])
    case nothing, unread

    /// - Returns: `nil` as long as there is no answer.
    init?(_ outcome: TownSearch.Outcome) {
        switch outcome {
        case .nothing: return nil
        case .failed: self = .unread
        case .found(let towns):
            // A town with coordinates that are not on Earth cannot be shown.
            let hits = towns.compactMap(TownHit.init)
            self = hits.isEmpty ? .nothing : .found(hits)
        }
    }

    /// The answer to what is typed now. The last one stays while the next is on its way, so that nothing jumps at
    /// every letter.
    @MainActor static func after(_ last: TownAnswer?, of search: TownSearch) -> TownAnswer? {
        let next = TownAnswer(search.outcome)
        return next != nil || search.text.trimmingCharacters(in: .whitespaces).isEmpty ? next : last
    }

    /// Why there are no towns.
    var sentence: LocalizedStringResource? {
        switch self {
        case .found: nil
        case .nothing: "No town found. Very small villages are not in the list."
        case .unread: "The town list could not be read."
        }
    }
}

struct TownHit: Equatable, Identifiable {
    let place: Place
    let name: String
    let area: String

    var id: Place.ID { place.id }

    init?(_ town: Town) {
        guard let place = Place(town: town) else { return nil }
        self.place = place
        name = town.name(in: Locale.current.language)
        let area = PlaceText.area(of: town)
        self.area = town.isPartOfCity
            ? String(
                localized: "Part of a town · \(area)", comment: "A district. The value is its region and country.")
            : area
    }
}

/// How high the words over the field of the low sheet may be. They scroll where they need more.
struct FootRoom: Equatable {
    /// The height of the window, and what the sheet needs besides those words, down to the window's end.
    let page: CGFloat
    var own: CGFloat
    /// What is above this stays in sight, if that leaves the words `least`.
    let edge: CGFloat
    /// The sheet never goes over this.
    let limit: CGFloat
    /// Two towns.
    var least: CGFloat = 112

    var height: CGFloat {
        let room = page - edge - own
        return room >= least ? room : max(44, page - limit - own)
    }

    /// Where the words are scrolled to at first: to their end, unless what lies there is higher than the room.
    /// Then it is read from its beginning.
    /// - Parameter last: the height of what is to be read first, at the end of the words.
    static func offset(of words: CGFloat, last: CGFloat, in room: CGFloat) -> CGFloat {
        max(0, words - max(last, room))
    }
}

/// What the low sheet offers for the current location.
struct LocationWay: Equatable {
    enum Button {
        case use, looking, settings
    }

    /// `nil` once the location is in the list.
    let button: Button?
    /// Why the last try brought nothing.
    let problem: LocationFailure?

    init(isLocating: Bool, problem: LocationFailure?, hasHere: Bool) {
        if hasHere {
            (button, self.problem) = (nil, nil)
        } else if isLocating {
            (button, self.problem) = (.looking, nil)
        } else {
            switch problem {
            case nil, .notAsked, .cancelled: (button, self.problem) = (.use, nil)
            case .notFound: (button, self.problem) = (.use, problem)
            case .denied, .restricted, .switchedOff: (button, self.problem) = (.settings, problem)
            }
        }
    }

    var sentence: LocalizedStringResource? {
        switch problem {
        case .denied: "WeatherFrog is not allowed to use your location."
        case .restricted: "The use of location is restricted on this device."
        case .switchedOff: "Location Services are switched off."
        case .notFound: "Your location could not be found."
        case nil, .notAsked, .cancelled: nil
        }
    }
}
