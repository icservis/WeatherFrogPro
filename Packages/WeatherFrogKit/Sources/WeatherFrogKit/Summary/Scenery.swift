/// The sky painted behind a moment or a day.
public enum Backdrop: Sendable, Hashable, CaseIterable {
    case sun, heat, rain, night, frost, cloud

    /// Frost is below zero once rounded, and keeps its own dusk sky through a freezing night.
    public init(condition: WeatherCondition, temperature: Double, isDaylight: Bool) {
        if temperature.rounded() < 0 {
            self = .frost
        } else if !isDaylight {
            self = .night
        } else if Falling(condition) != .none {
            self = .rain
        } else if temperature >= 30 || condition == .heat {
            self = .heat
        } else {
            switch condition {
            case .mostlyCloudy, .cloudy, .fog, .haze, .wind, .unknown: self = .cloud
            default: self = .sun
            }
        }
    }
}

/// What falls in front of the sky.
public enum Falling: Sendable, Hashable, CaseIterable {
    case none, rain, snow

    public init(_ condition: WeatherCondition) {
        switch condition {
        case .lightSnow, .snow, .heavySnow, .sleet:
            self = .snow
        case .drizzle, .rain, .heavyRain, .freezingRain, .hail, .thunderstorm, .severeStorm:
            self = .rain
        case .clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy, .fog, .haze, .wind, .heat, .cold, .unknown:
            self = .none
        }
    }
}

/// Sky and weather of one picture.
public struct Scenery: Sendable, Hashable {
    public let backdrop: Backdrop
    public let falling: Falling

    public init(condition: WeatherCondition, temperature: Double, isDaylight: Bool) {
        backdrop = Backdrop(condition: condition, temperature: temperature, isDaylight: isDaylight)
        falling = Falling(condition)
    }

    /// The same picture as that sky.
    public init(_ sky: SkyWeather) {
        backdrop = sky.backdrop
        falling = switch sky.fall {
        case .none: .none
        case .rain, .hail: .rain
        case .snow, .sleet: .snow
        }
    }
}
