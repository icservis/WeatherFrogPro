import WeatherFrogKit

/// Which page a phone-sized window shows.
enum PhonePage: Sendable, Hashable {
    /// No place at all, or "My location" without a position.
    case start
    /// The place has no valid weather, or none yet.
    case noWeather
    case today
    case places

    /// - Parameter isSearchingHere: "My location" is chosen and there is no position yet.
    init(
        window page: WindowState.Page, isFinding: Bool, hasPlaces: Bool, isSearchingHere: Bool, hasWeather: Bool
    ) {
        self = if isFinding || (page == .places && hasPlaces) {
            .places
        } else if !hasPlaces || isSearchingHere {
            .start
        } else {
            hasWeather ? .today : .noWeather
        }
    }
}
