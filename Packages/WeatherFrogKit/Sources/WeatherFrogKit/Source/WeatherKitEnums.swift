import WeatherKit

extension WeatherKitMapping {
    static func condition(_ condition: WeatherKit.WeatherCondition) -> WeatherCondition {
        switch condition {
        case .clear: .clear
        case .mostlyClear: .mostlyClear
        case .partlyCloudy: .partlyCloudy
        case .mostlyCloudy: .mostlyCloudy
        case .cloudy: .cloudy
        case .foggy: .fog
        case .haze, .smoky, .blowingDust: .haze
        case .breezy, .windy: .wind
        case .drizzle: .drizzle
        case .rain, .sunShowers: .rain
        case .heavyRain: .heavyRain
        case .freezingDrizzle, .freezingRain: .freezingRain
        case .sleet, .wintryMix: .sleet
        case .hail: .hail
        case .flurries, .sunFlurries: .lightSnow
        case .snow, .blowingSnow: .snow
        case .heavySnow, .blizzard: .heavySnow
        case .isolatedThunderstorms, .scatteredThunderstorms, .thunderstorms: .thunderstorm
        case .strongStorms, .tropicalStorm, .hurricane: .severeStorm
        case .hot: .heat
        case .frigid: .cold
        @unknown default: .unknown
        }
    }

    static func precipitation(_ precipitation: Precipitation) -> PrecipitationKind {
        switch precipitation {
        case .none: PrecipitationKind.none
        case .rain: .rain
        case .snow: .snow
        case .sleet: .sleet
        case .hail: .hail
        case .mixed: .mixed
        @unknown default: .unknown
        }
    }

    static func severity(_ severity: WeatherSeverity) -> OfficialWarning.Severity {
        switch severity {
        case .minor: .minor
        case .moderate: .moderate
        case .severe: .severe
        case .extreme: .extreme
        case .unknown: .unknown
        @unknown default: .unknown
        }
    }

    static func coverage(_ kind: WeatherAvailability.AvailabilityKind) -> WarningReport.Coverage {
        switch kind {
        case .available: .available
        case .temporarilyUnavailable: .temporarilyUnavailable
        case .unsupported: .unsupported
        case .unknown: .unknown
        @unknown default: .unknown
        }
    }
}
