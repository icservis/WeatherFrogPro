import Foundation

public struct HourForecast: Sendable, Hashable, Codable, Identifiable {
    /// The start of the hour.
    public let date: Date
    public let condition: WeatherCondition
    public let symbolName: String
    public let isDaylight: Bool
    public let temperature: Double
    public let feelsLike: Double
    public let dewPoint: Double
    public let precipitation: PrecipitationKind
    public let precipitationChance: Double
    /// Water equivalent in mm, snow included.
    public let precipitationAmount: Double
    /// Depth of new snow in mm.
    public let snowfall: Double
    public let humidity: Double
    public let pressure: Double
    public let cloudCover: Double
    public let visibility: Double
    public let uvIndex: Int
    public let wind: Wind

    public var id: Date { date }

    public init(
        date: Date, condition: WeatherCondition, symbolName: String, isDaylight: Bool,
        temperature: Double, feelsLike: Double, dewPoint: Double, precipitation: PrecipitationKind,
        precipitationChance: Double, precipitationAmount: Double, snowfall: Double,
        humidity: Double, pressure: Double, cloudCover: Double, visibility: Double,
        uvIndex: Int, wind: Wind
    ) {
        self.date = date
        self.condition = condition
        self.symbolName = symbolName
        self.isDaylight = isDaylight
        self.temperature = temperature
        self.feelsLike = feelsLike
        self.dewPoint = dewPoint
        self.precipitation = precipitation
        self.precipitationChance = precipitationChance
        self.precipitationAmount = precipitationAmount
        self.snowfall = snowfall
        self.humidity = humidity
        self.pressure = pressure
        self.cloudCover = cloudCover
        self.visibility = visibility
        self.uvIndex = uvIndex
        self.wind = wind
    }
}

extension Sequence<HourForecast> {
    /// The hour that `date` falls into.
    public func hour(containing date: Date) -> HourForecast? {
        first { $0.date <= date && date < LocalHours.end(of: $0) }
    }
}
