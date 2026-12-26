import Foundation
import WeatherFrogKit

/// What stands in the place of the number on a page without weather.
enum SceneSign: Sendable, Hashable {
    /// Three dots, while something is on its way.
    case dots
    /// "Zzz", while the frog sleeps.
    case asleep
    case question
}

extension ForecastError {
    /// Why there is no weather, or nothing newer.
    var sentence: LocalizedStringResource {
        switch self {
        case .offline: "The weather service can't be reached. Check your internet connection."
        case .notPermitted: "WeatherKit refused this app. It may not be switched on for it."
        case .cancelled, .unavailable: "The weather is unavailable right now."
        }
    }
}

/// What the page of a place says while there is no valid weather.
struct WaitingScene {
    let sentence: LocalizedStringResource
    let sign: SceneSign
    let offersRetry: Bool

    /// - Parameter isQuiet: the first moment, in which an answer from the store may still come.
    /// - Returns: `nil` while there is nothing to say.
    init?(_ state: WeatherModel.State, isQuiet: Bool = false) {
        switch state {
        case .noPlace, .forecast:
            return nil
        case .loading(isSlow: false):
            if isQuiet { return nil }
            (sentence, sign, offersRetry) = ("Loading the weather…", .dots, false)
        case .loading(isSlow: true):
            (sentence, sign, offersRetry) = (
                "The weather service is not answering. Check your internet connection.", .dots, true)
        case .failed(let error):
            (sentence, sign, offersRetry) = (error.sentence, .asleep, true)
        }
    }
}

/// How it stands with the search for the device, on the page that offers it.
enum StartScene: Sendable, Hashable, CaseIterable {
    case first, looking, denied, switchedOff, restricted, lost

    /// The first way out on the sheet, under the field.
    enum Way: Sendable, Hashable {
        case locate, wait, openSettings
    }

    init(isLocating: Bool, problem: LocationFailure?) {
        self = if isLocating {
            .looking
        } else {
            switch problem {
            case nil: .first
            case .denied: .denied
            case .switchedOff: .switchedOff
            case .restricted: .restricted
            case .notAsked, .notFound, .cancelled: .lost
            }
        }
    }

    var sentence: LocalizedStringResource {
        switch self {
        case .first: "Pick a town, and the frog will tell you its weather."
        case .looking: "Looking for where you are…"
        case .denied: "WeatherFrog is not allowed to use your location."
        case .switchedOff: "Location Services are switched off."
        case .restricted: "The use of location is restricted on this device."
        case .lost: "Your location could not be found."
        }
    }

    var way: Way {
        switch self {
        case .first, .lost: .locate
        case .looking: .wait
        case .denied, .switchedOff, .restricted: .openSettings
        }
    }
}
