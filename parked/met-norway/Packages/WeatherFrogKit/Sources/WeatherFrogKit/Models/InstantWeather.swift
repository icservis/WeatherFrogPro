/// Values valid at one moment. Temperatures in °C, pressure in hPa, wind in m/s,
/// directions in degrees, fractions and humidity in percent.
public struct InstantWeather: Sendable, Hashable, Decodable {
    public let airPressureAtSeaLevel: Double?
    public let airTemperature: Double?
    public let airTemperaturePercentile10: Double?
    public let airTemperaturePercentile90: Double?
    public let apparentAirTemperature: Double?
    public let cloudAreaFraction: Double?
    public let cloudAreaFractionHigh: Double?
    public let cloudAreaFractionLow: Double?
    public let cloudAreaFractionMedium: Double?
    public let dewPointTemperature: Double?
    public let fogAreaFraction: Double?
    public let relativeHumidity: Double?
    public let ultravioletIndexClearSky: Double?
    public let windFromDirection: Double?
    public let windSpeed: Double?
    public let windSpeedOfGust: Double?
    public let windSpeedPercentile10: Double?
    public let windSpeedPercentile90: Double?

    enum CodingKeys: String, CodingKey {
        case airPressureAtSeaLevel = "air_pressure_at_sea_level"
        case airTemperature = "air_temperature"
        case airTemperaturePercentile10 = "air_temperature_percentile_10"
        case airTemperaturePercentile90 = "air_temperature_percentile_90"
        case apparentAirTemperature = "apparent_air_temperature"
        case cloudAreaFraction = "cloud_area_fraction"
        case cloudAreaFractionHigh = "cloud_area_fraction_high"
        case cloudAreaFractionLow = "cloud_area_fraction_low"
        case cloudAreaFractionMedium = "cloud_area_fraction_medium"
        case dewPointTemperature = "dew_point_temperature"
        case fogAreaFraction = "fog_area_fraction"
        case relativeHumidity = "relative_humidity"
        case ultravioletIndexClearSky = "ultraviolet_index_clear_sky"
        case windFromDirection = "wind_from_direction"
        case windSpeed = "wind_speed"
        case windSpeedOfGust = "wind_speed_of_gust"
        case windSpeedPercentile10 = "wind_speed_percentile_10"
        case windSpeedPercentile90 = "wind_speed_percentile_90"
    }
}
