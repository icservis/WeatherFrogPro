import Foundation

/// A time is `nil` when it does not happen that day, as in polar night and polar day.
/// `noon` is `nil` too while the sun stays below the horizon.
public struct SunTimes: Sendable, Hashable, Codable {
    public let dawn: Date?
    public let sunrise: Date?
    public let noon: Date?
    public let sunset: Date?
    public let dusk: Date?

    public init(dawn: Date?, sunrise: Date?, noon: Date?, sunset: Date?, dusk: Date?) {
        self.dawn = dawn
        self.sunrise = sunrise
        self.noon = noon
        self.sunset = sunset
        self.dusk = dusk
    }
}

public struct DayForecast: Sendable, Hashable, Codable, Identifiable {
    /// The start of the day at the place.
    public let date: Date
    public let condition: WeatherCondition
    public let symbolName: String
    public let high: Double
    public let low: Double
    public let precipitation: PrecipitationKind
    public let precipitationChance: Double
    /// Water equivalent in mm, snow included.
    public let precipitationAmount: Double
    /// Depth of new snow in mm.
    public let snowfall: Double
    public let uvIndex: Int
    public let wind: Wind
    public let sun: SunTimes

    public var id: Date { date }

    public init(
        date: Date, condition: WeatherCondition, symbolName: String, high: Double, low: Double,
        precipitation: PrecipitationKind, precipitationChance: Double, precipitationAmount: Double,
        snowfall: Double, uvIndex: Int, wind: Wind, sun: SunTimes
    ) {
        self.date = date
        self.condition = condition
        self.symbolName = symbolName
        self.high = high
        self.low = low
        self.precipitation = precipitation
        self.precipitationChance = precipitationChance
        self.precipitationAmount = precipitationAmount
        self.snowfall = snowfall
        self.uvIndex = uvIndex
        self.wind = wind
        self.sun = sun
    }
}
