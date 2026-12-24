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
}
