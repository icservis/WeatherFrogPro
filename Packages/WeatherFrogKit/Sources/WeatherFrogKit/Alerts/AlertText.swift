import Foundation

extension WeatherAlert {
    /// One sentence with the time and a number, in the language of the format's locale.
    /// An official warning is quoted unaltered, with its region and the name of the agency below it.
    public func text(_ format: WeatherFormat, timeZone: TimeZone) -> String {
        if let warning {
            return [warning.summary, warning.region, warning.agency].compactMap(\.self).joined(separator: "\n")
        }
        let time = ClockTime(start, locale: format.locale, timeZone: timeZone)
        let worst = ClockTime(worstAt, locale: format.locale, timeZone: timeZone)
        let sentence = turn(format, time: time, worst: worst)
            ?? rise(format, time: time) ?? sentence(format, time: time)
        // A 12-hour clock may end in a full stop of its own, as Czech "odp." does.
        return sentence.hasSuffix("..") ? String(sentence.dropLast()) : sentence
    }

    /// The page to open for an official warning.
    public var link: URL? { warning?.detailsURL }

    /// For a spell that begins as one thing and becomes a worse one, so that neither time is false.
    private func turn(_ format: WeatherFormat, time: ClockTime, worst: ClockTime) -> String? {
        guard let opening, start < worstAt else { return nil }
        let words = Wording(for: format.locale)
        let water = format.roughRainAmount(amount ?? 0)
        return switch (opening.kind, kind) {
        case (.rain, .heavyRain):
            String(
                localized: "alert.rainThenHeavyRain",
                defaultValue: "Rain from \(time.text), heavy from \(worst.text), about \(water).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: rain starts and later becomes heavy.")
        case (.rain, .snow):
            String(
                localized: "alert.rainThenSnow",
                defaultValue: "Rain from \(time.text), snow from \(worst.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: rain starts and later turns to snow.")
        case (.rain, .heavySnow):
            String(
                localized: "alert.rainThenHeavySnow",
                defaultValue: "Rain from \(time.text), heavy snow from \(worst.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: rain starts and later turns to heavy snow.")
        case (.snow, .heavySnow):
            String(
                localized: "alert.snowThenHeavySnow",
                defaultValue: "Snow from \(time.text), heavy from \(worst.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: snow starts and later becomes heavy.")
        case (.snow, .rain):
            String(
                localized: "alert.snowThenRain",
                defaultValue: "Snow from \(time.text), rain from \(worst.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: snow starts and later turns to rain.")
        case (.snow, .heavyRain):
            String(
                localized: "alert.snowThenHeavyRain",
                defaultValue: "Snow from \(time.text), heavy rain from \(worst.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: snow starts and later turns to heavy rain.")
        case (.thunderstorm, .thunderstorm):
            if time.takesVe {
                String(
                    localized: "alert.thunderstormThenSevere.ve",
                    defaultValue: "Thunderstorm at \(time.text), severe from \(worst.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: a thunderstorm, later severe. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "alert.thunderstormThenSevere",
                    defaultValue: "Thunderstorm at \(time.text), severe from \(worst.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: a thunderstorm comes and later becomes severe.")
            }
        // Light rain that becomes plain rain is rain from the start, and gusts are said as "up to".
        default: nil
        }
    }

    /// For what is there already and gets stronger without changing its name.
    private func rise(_ format: WeatherFormat, time: ClockTime) -> String? {
        guard opening?.kind == kind, start == worstAt else { return nil }
        let words = Wording(for: format.locale)
        let water = format.roughRainAmount(amount ?? 0)
        return switch kind {
        case .rain:
            String(
                localized: "alert.heavierRain", defaultValue: "Heavier rain from \(time.text), about \(water).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: rain that is already falling, or was announced, gets stronger.")
        case .snow:
            String(
                localized: "alert.heavierSnow",
                defaultValue: "Heavier snow from \(time.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: snow that is already falling, or was announced, gets stronger.")
        default: nil
        }
    }

    private func sentence(_ format: WeatherFormat, time: ClockTime) -> String {
        let words = Wording(for: format.locale)
        let water = format.roughRainAmount(amount ?? 0)
        return switch kind {
        case .rain:
            String(
                localized: "alert.rain", defaultValue: "Rain from \(time.text), about \(water).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: when rain starts and how much falls.")
        case .heavyRain:
            String(
                localized: "alert.heavyRain", defaultValue: "Heavy rain from \(time.text), about \(water).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: when heavy rain starts and how much falls.")
        case .snow:
            String(
                localized: "alert.snow", defaultValue: "Snow from \(time.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: when snow starts and how much falls, as melted water.")
        case .heavySnow:
            String(
                localized: "alert.heavySnow", defaultValue: "Heavy snow from \(time.text), about \(water) of water.",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: when heavy snow starts and how much falls, as melted water.")
        case .thunderstorm where level > 3:
            if time.takesVe {
                String(
                    localized: "alert.severeStorm.ve", defaultValue: "Severe storm at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: when a severe storm comes. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "alert.severeStorm", defaultValue: "Severe storm at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: when a severe storm comes.")
            }
        case .thunderstorm:
            if time.takesVe {
                String(
                    localized: "alert.thunderstorm.ve", defaultValue: "Thunderstorm at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: when a thunderstorm comes. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "alert.thunderstorm", defaultValue: "Thunderstorm at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Notification: when a thunderstorm comes.")
            }
        case .ice:
            String(
                localized: "alert.ice", defaultValue: "Freezing rain from \(time.text).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: when freezing rain starts.")
        case .stormWind:
            String(
                localized: "alert.gusts", defaultValue: "Gusts up to \(format.windSpeed(gust ?? 0)) from \(time.text).",
                bundle: words.bundle, locale: words.locale,
                comment: "Notification: the strongest gust, then when the strong wind starts.")
        case .officialWarning:
            ""
        }
    }
}

extension WeatherFormat {
    /// For a sentence that says "about": whole millimetres. Inches keep their decimals, being so much longer.
    func roughRainAmount(_ millimeters: Double) -> String {
        guard rainUnit == .millimeters else { return rainAmount(millimeters) }
        return Measurement(value: max(1, millimeters.rounded()), unit: UnitLength.millimeters).formatted(
            .measurement(
                width: .abbreviated, usage: .asProvided,
                numberFormatStyle: .number.precision(.fractionLength(0)).grouping(.never))
                .locale(locale))
    }
}
