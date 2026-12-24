import Foundation

public struct Wind: Sendable, Hashable, Codable {
    public let speed: Double
    /// Not known for every place and hour.
    public let gust: Double?
    /// Where the wind comes from, in degrees clockwise from north.
    public let direction: Double

    public init(speed: Double, gust: Double?, direction: Double) {
        self.speed = speed
        self.gust = gust
        self.direction = direction
    }
}

public struct CurrentWeather: Sendable, Hashable, Codable {
    public let date: Date
    public let condition: WeatherCondition
    /// SF Symbol for the condition, day or night.
    public let symbolName: String
    public let isDaylight: Bool
    public let temperature: Double
    public let feelsLike: Double
    public let dewPoint: Double
    public let humidity: Double
    public let pressure: Double
    public let cloudCover: Double
    public let visibility: Double
    public let uvIndex: Int
    public let wind: Wind

    public init(
        date: Date, condition: WeatherCondition, symbolName: String, isDaylight: Bool,
        temperature: Double, feelsLike: Double, dewPoint: Double, humidity: Double,
        pressure: Double, cloudCover: Double, visibility: Double, uvIndex: Int, wind: Wind
    ) {
        self.date = date
        self.condition = condition
        self.symbolName = symbolName
        self.isDaylight = isDaylight
        self.temperature = temperature
        self.feelsLike = feelsLike
        self.dewPoint = dewPoint
        self.humidity = humidity
        self.pressure = pressure
        self.cloudCover = cloudCover
        self.visibility = visibility
        self.uvIndex = uvIndex
        self.wind = wind
    }
}
