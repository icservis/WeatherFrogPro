/// Which sky stands behind a day.
public enum Sky: Sendable, Hashable {
    case day, wet, frost, night

    /// The sky of this moment. Night comes first, then frost, which says more than the rain or snow in it.
    public init(condition: WeatherCondition, temperature: Double, isDaylight: Bool) {
        if !isDaylight {
            self = .night
        } else if temperature < 0 {
            self = .frost
        } else {
            self = condition.isWet ? .wet : .day
        }
    }

    /// The sky of a whole day, which is never night. Frost when it goes below zero at all.
    public init(day: DayForecast) {
        self.init(condition: day.condition, temperature: day.low, isDaylight: true)
    }
}

extension WeatherCondition {
    fileprivate var isWet: Bool {
        switch self {
        case .drizzle, .rain, .heavyRain, .freezingRain, .sleet, .hail, .lightSnow, .snow, .heavySnow,
             .thunderstorm, .severeStorm:
            true
        case .clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy, .fog, .haze, .wind, .heat, .cold, .unknown:
            false
        }
    }
}
