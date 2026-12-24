/// Our own list of weather conditions, small enough to give each one a frog mood and an alert level.
public enum WeatherCondition: String, Sendable, Hashable, Codable, CaseIterable {
    case clear
    case mostlyClear
    case partlyCloudy
    case mostlyCloudy
    case cloudy
    case fog
    /// Haze, smoke or blowing dust.
    case haze
    case wind

    case drizzle
    case rain
    case heavyRain
    case freezingRain
    case sleet
    case hail

    case lightSnow
    case snow
    case heavySnow

    case thunderstorm
    /// Strong storms, tropical storms and hurricanes.
    case severeStorm

    case heat
    case cold

    /// A condition the service added after this version was written.
    case unknown
}

public enum PrecipitationKind: String, Sendable, Hashable, Codable, CaseIterable {
    case none
    case rain
    case snow
    case sleet
    case hail
    case mixed
    case unknown
}
