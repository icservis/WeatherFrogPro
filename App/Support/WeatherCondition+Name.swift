import Foundation
import WeatherFrogKit

extension WeatherCondition {
    var name: LocalizedStringResource {
        switch self {
        case .clear: "Clear"
        case .mostlyClear: "Mostly clear"
        case .partlyCloudy: "Partly cloudy"
        case .mostlyCloudy: "Mostly cloudy"
        case .cloudy: "Cloudy"
        case .fog: "Fog"
        case .haze: "Haze"
        case .wind: "Windy"
        case .drizzle: "Drizzle"
        case .rain: "Rain"
        case .heavyRain: "Heavy rain"
        case .freezingRain: "Freezing rain"
        case .sleet: "Sleet"
        case .hail: "Hail"
        case .lightSnow: "Light snow"
        case .snow: "Snow"
        case .heavySnow: "Heavy snow"
        case .thunderstorm: "Thunderstorm"
        case .severeStorm: "Severe storm"
        case .heat: "Hot"
        case .cold: "Cold"
        case .unknown: "Unknown conditions"
        }
    }

    /// The condition of a town as one sentence. One key for each, so that a language can put the
    /// town where it needs no declension.
    func sentence(in town: String) -> LocalizedStringResource {
        return switch self {
        case .clear: LocalizedStringResource("Clear in \(town)")
        case .mostlyClear: LocalizedStringResource("Mostly clear in \(town)")
        case .partlyCloudy: LocalizedStringResource("Partly cloudy in \(town)")
        case .mostlyCloudy: LocalizedStringResource("Mostly cloudy in \(town)")
        case .cloudy: LocalizedStringResource("Cloudy in \(town)")
        case .fog: LocalizedStringResource("Fog in \(town)")
        case .haze: LocalizedStringResource("Haze in \(town)")
        case .wind: LocalizedStringResource("Windy in \(town)")
        case .drizzle: LocalizedStringResource("Drizzle in \(town)")
        case .rain: LocalizedStringResource(
            "town.rain", defaultValue: "Rain in \(town)")
        case .heavyRain: LocalizedStringResource("Heavy rain in \(town)")
        case .freezingRain: LocalizedStringResource("Freezing rain in \(town)")
        case .sleet: LocalizedStringResource("Sleet in \(town)")
        case .hail: LocalizedStringResource("Hail in \(town)")
        case .lightSnow: LocalizedStringResource("Light snow in \(town)")
        case .snow: LocalizedStringResource("Snow in \(town)")
        case .heavySnow: LocalizedStringResource("Heavy snow in \(town)")
        case .thunderstorm: LocalizedStringResource("Thunderstorm in \(town)")
        case .severeStorm: LocalizedStringResource("Severe storm in \(town)")
        case .heat: LocalizedStringResource("Hot in \(town)")
        case .cold: LocalizedStringResource("Cold in \(town)")
        case .unknown: LocalizedStringResource("Unknown conditions in \(town)")
        }
    }
}
