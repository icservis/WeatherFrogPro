import Foundation

/// From which numbers on the weather counts, and how bad it is.
enum AlertRules {
    /// How far ahead a spell may start, and how much of it is looked at: from its start, or from now once it runs.
    static let horizon: TimeInterval = 12 * LocalHours.length

    // Our own bar, above the 30 % and 0.1 mm at which `Outlook` calls an hour wet, so that a drizzle does
    // not ring. In 2014 the symbol alone decided.
    static let rainChance = 0.5
    static let rainAmount = 0.5

    // 2014 told "Light Rain" (level "High") from "Rain" ("Middle") by the symbol. In numbers: the glossary
    // of the American Meteorological Society, light up to 2.5 mm in an hour, heavy above 7.6, rounded.
    static let plainRain = 2.5
    static let heavyRain = 7.5

    // 2014 told "Snow Sun" ("High") from "Snow" ("Middle"). In numbers: depth of new snow in mm an hour, from
    // the German weather service's warnings for low land. More than 5 cm in 6 hours is notable, more than 10 cm
    // is severe. That is 8.3 and 16.7 an hour, rounded.
    static let plainSnow = 8.0
    static let heavySnow = 17.0

    // 2014 did not look at the wind. The Beaufort scale in m/s, rounded: strong gale 20.8, storm 24.5,
    // hurricane force 32.7.
    static let strongGale = 21.0
    static let storm = 25.0
    static let hurricane = 33.0

    struct Reading {
        let kind: WeatherAlert.Kind
        let level: Int
    }

    /// Sleet counts as snow when some of it stays on the ground.
    static func isSnow(_ hour: HourForecast) -> Bool {
        hour.precipitation == .snow || [.sleet, .mixed].contains(hour.precipitation) && hour.snowfall > 0
    }

    /// Rain and snow.
    static func falling(_ hour: HourForecast) -> Reading? {
        guard hour.precipitationChance >= rainChance, hour.precipitationAmount >= rainAmount else { return nil }
        if isSnow(hour) {
            // The service's own word counts too, as the symbol did in 2014.
            if hour.snowfall >= heavySnow || hour.condition == .heavySnow { return Reading(kind: .heavySnow, level: 3) }
            return Reading(kind: .snow, level: hour.snowfall >= plainSnow ? 2 : 1)
        }
        if hour.precipitationAmount >= heavyRain || hour.condition == .heavyRain {
            return Reading(kind: .heavyRain, level: 3)
        }
        return Reading(kind: .rain, level: hour.precipitationAmount >= plainRain ? 2 : 1)
    }

    /// The level "Low" of 2014 rang for thunder alone, though its list missed some of the thunder symbols.
    /// Hail was not among the symbols; it falls from thunderclouds.
    static func storm(_ hour: HourForecast) -> Reading? {
        guard Outlook.isWet(hour) else { return nil }
        return switch hour.condition {
        case .thunderstorm, .hail: Reading(kind: .thunderstorm, level: 3)
        case .severeStorm: Reading(kind: .thunderstorm, level: 4)
        default: nil
        }
    }

    /// 2014 had no freezing rain. A little of it is enough to be dangerous, so any wet hour counts.
    static func ice(_ hour: HourForecast) -> Reading? {
        Outlook.isWet(hour) && hour.condition == .freezingRain ? Reading(kind: .ice, level: 3) : nil
    }

    static func wind(_ hour: HourForecast) -> Reading? {
        let speed = strongestWind(hour)
        guard speed >= strongGale else { return nil }
        return Reading(kind: .stormWind, level: speed >= hurricane ? 4 : speed >= storm ? 3 : 2)
    }

    /// Gusts are not known for every hour.
    static func strongestWind(_ hour: HourForecast) -> Double { max(hour.wind.speed, hour.wind.gust ?? 0) }

    /// Four levels on both sides. A warning of unknown severity is still a warning.
    static func level(_ severity: OfficialWarning.Severity) -> Int {
        switch severity {
        case .minor: 1
        case .moderate, .unknown: 2
        case .severe: 3
        case .extreme: 4
        }
    }
}

extension WeatherAlert {
    /// The spells worth an alert of their own that are running or start within `horizon`, in order of their start.
    /// - Parameter hours: may have gaps. A missing hour is treated as a dry one, but it hides the end of a spell.
    static func spells(
        in hours: [HourForecast], now: Date, horizon: TimeInterval = AlertRules.horizon
    ) -> [WeatherAlert] {
        let all = allSpells(in: hours, now: now, horizon: horizon)
        return all.filter { spell in spell.lastKnown > now && !all.contains { $0.covers(spell) } }
    }

    /// Also those that are over, as far as the hours go back, and rain that belongs to a thunderstorm.
    static func allSpells(
        in hours: [HourForecast], now: Date, horizon: TimeInterval = AlertRules.horizon
    ) -> [WeatherAlert] {
        let hours = LocalHours.ordered(hours)
        func found(_ reading: (HourForecast) -> AlertRules.Reading?) -> [WeatherAlert] {
            spells(in: hours, now: now, belongs: { reading($0) != nil }, reading: reading)
        }
        let falling = spells(in: hours, now: now, belongs: Outlook.isWet, reading: AlertRules.falling)
        let all = falling + found(AlertRules.storm) + found(AlertRules.ice) + found(AlertRules.wind)
        return all.filter { $0.start < now.addingTimeInterval(horizon) }.sorted { $0.start < $1.start }
    }

    /// The next spell to start, however far ahead, or else a warning. For looking at a notification.
    /// Without a condition, because a build on WeatherKit has `DEBUG` in the app but not in this package.
    public static func next(in forecast: Forecast, now: Date) -> WeatherAlert? {
        spells(in: forecast.hours?.value ?? [], now: now, horizon: .infinity).first { $0.start > now }
            ?? forecast.warnings.flatMap { warnings(in: $0.value, now: now).first }
    }

    static func warnings(in report: WarningReport, now: Date) -> [WeatherAlert] {
        var alerts: [WeatherAlert] = []
        for warning in report.warnings {
            let alert = WeatherAlert(
                kind: .officialWarning, level: AlertRules.level(warning.severity), start: now, warning: warning)
            // The same warning may be listed twice; the worse one counts.
            if let index = alerts.firstIndex(where: { $0.warning?.key == warning.key }) {
                if alert.level > alerts[index].level { alerts[index] = alert }
            } else {
                alerts.append(alert)
            }
        }
        return alerts
    }

    /// - Parameters:
    ///   - belongs: the hour is part of a spell.
    ///   - reading: the hour is bad enough to ring. A spell starts with the first such hour.
    private static func spells(
        in hours: [HourForecast], now: Date, belongs: (HourForecast) -> Bool,
        reading: (HourForecast) -> AlertRules.Reading?
    ) -> [WeatherAlert] {
        var runs: [[HourForecast]] = []
        for hour in hours where belongs(hour) {
            // One dry hour does not end a spell.
            if let last = runs.last?.last, hour.date <= LocalHours.end(of: last).addingTimeInterval(LocalHours.length) {
                runs[runs.count - 1].append(hour)
            } else {
                runs.append([hour])
            }
        }
        let known = Set(hours.map(\.date))
        return runs.compactMap { spell(of: $0, now: now, known: known, reading: reading) }
    }

    /// - Parameter known: the start of every hour of the forecast.
    private static func spell(
        of run: [HourForecast], now: Date, known: Set<Date>, reading: (HourForecast) -> AlertRules.Reading?
    ) -> WeatherAlert? {
        guard let first = run.first(where: { reading($0) != nil }), let opening = reading(first) else { return nil }
        let limit = max(first.date, now).addingTimeInterval(AlertRules.horizon)
        let part = run.filter { $0.date >= first.date && $0.date < limit }
        var worst = (hour: first, reading: opening)
        var levelSoFar = 0
        for hour in part {
            guard let next = reading(hour) else { continue }
            if next.level > worst.reading.level { worst = (hour, next) }
            if hour.date <= now { levelSoFar = max(levelSoFar, next.level) }
        }
        guard let last = part.last else { return nil }
        let end = LocalHours.end(of: last)

        /// Only what the sentence speaks of: rain does not count as snow, nor snow as rain.
        func amount(from start: Date, _ kinds: [Kind]) -> Double? {
            guard [.rain, .heavyRain, .snow, .heavySnow].contains(worst.reading.kind) else { return nil }
            let isSnow = Set(kinds.map { $0 == .snow || $0 == .heavySnow })
            return part.filter { $0.date >= start && isSnow.contains(AlertRules.isSnow($0)) }
                .reduce(0) { $0 + $1.precipitationAmount }
        }
        return WeatherAlert(
            kind: worst.reading.kind, level: worst.reading.level, start: first.date,
            end: last == run.last && known.contains(end) ? end : nil, lastKnown: end, worstAt: worst.hour.date,
            opening: opening.level < worst.reading.level
                ? Opening(kind: opening.kind, level: opening.level) : nil,
            levelSoFar: levelSoFar, amount: amount(from: first.date, [opening.kind, worst.reading.kind]),
            amountFromWorst: amount(from: worst.hour.date, [worst.reading.kind]),
            gust: worst.reading.kind == .stormWind ? part.map(AlertRules.strongestWind).max() : nil)
    }
}
