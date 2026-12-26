import Foundation
import WeatherFrogKit

/// What a day of a wide window tells once it is open, ready to be measured.
struct DayWords: Sendable, Hashable, Identifiable {
    struct Part: Sendable, Hashable, Identifiable {
        let name: String
        let temperature: String
        let spokenTemperature: String
        let symbolName: String
        let condition: WeatherCondition
        /// Only where it is worth a word.
        let chance: String?

        var id: String { name }
    }

    /// The start of the day.
    let date: Date
    let head: [Phrase]
    let parts: [Part]
    /// Sun and wind, each on a line of its own.
    let facts: [Phrase]
    /// The same with the wind and its gusts in one.
    let shortFacts: [Phrase]
    /// The temperature through the day.
    let course: DayCourse?
    /// Whether the strip of the hours reaches the day.
    let hasHours: Bool

    var id: Date { date }

    /// Fewer hours make no day worth telling.
    private static let leastHours = 3

    init(
        date: Date, day: DayForecast, forecast: Forecast, timeZone: TimeZone, now: Date, format: WeatherFormat,
        bundle: Bundle = .main
    ) {
        self.date = date
        let tale = DayTale(date: date, day: day, forecast: forecast, timeZone: timeZone, now: now, format: format)
        func word(_ resource: LocalizedStringResource) -> String {
            bundle.localizedString(forKey: resource.key, value: nil, table: nil)
        }

        let sky = word(day.condition.name)
        let day = (value: day, date: date.formatted(.inZone(timeZone).day().month(.wide).locale(format.locale)))
        let chance = format.percent(day.value.precipitationChance)
        head = [
            Phrase(text: "\(day.date), \(sky)", strong: [sky]),
            tale.comparison.map { Phrase(text: $0) },
            tale.showsChance
                ? Phrase(text: String(
                    localized: "Chance of precipitation \(chance)", bundle: bundle,
                    comment: "The variable is a percentage."))
                : nil,
        ].compactMap(\.self)

        let hasParts = tale.hours.count >= Self.leastHours
        parts = !hasParts ? [] : tale.parts.map { part in
            Part(
                name: word(part.name.title), temperature: format.temperature(part.temperature),
                spokenTemperature: format.spokenTemperature(part.temperature), symbolName: part.symbolName,
                condition: part.condition,
                chance: part.showsChance ? format.percent(part.precipitationChance) : nil)
        }
        course = DayReach(day.value).flatMap { DayCourse(tale.hours, reach: $0) }
        let end = HourRun.end(for: forecast.hours?.value ?? [], now: now)
        hasHours = tale.hours.count { $0.date < end } >= Self.leastHours

        let sun = Self.sun(tale.sun, bundle: bundle)
        let (wind, short) = Self.wind(day.value.wind, format: format, bundle: bundle)
        facts = sun + wind
        shortFacts = sun + short
    }

    private static func sun(_ sun: SunLabels, bundle: Bundle) -> [Phrase] {
        if let whole = sun.wholeDay { return [Phrase(text: whole)] }
        return [
            sun.sunrise.map {
                Phrase(
                    text: String(localized: "Sunrise \($0)", bundle: bundle, comment: "The variable is a time of day."),
                    strong: [$0])
            },
            sun.sunset.map {
                Phrase(
                    text: String(localized: "Sunset \($0)", bundle: bundle, comment: "The variable is a time of day."),
                    strong: [$0])
            },
            sun.length.map {
                Phrase(
                    text: String(
                        localized: "Daylight \($0)", bundle: bundle,
                        comment: "Time from sunrise to sunset, as in Daylight 16 h 20 min."),
                    strong: [$0])
            },
        ].compactMap(\.self)
    }

    /// In two lines, and in one.
    private static func wind(_ wind: Wind, format: WeatherFormat, bundle: Bundle) -> ([Phrase], [Phrase]) {
        guard wind.speed.isFinite else { return ([], []) }
        let from = WindFrom(wind)
        let air = [format.windSpeed(wind.speed), from?.short(in: bundle)].compactMap(\.self).joined(separator: " ")
        let spoken = [from?.text(locale: format.locale), format.spokenWindSpeed(wind.speed)]
            .compactMap(\.self).joined(separator: ", ")
        let own = Phrase(
            text: String(
                localized: "Wind \(air)", bundle: bundle,
                comment: "Chart readout: wind speed."),
            strong: [air], spoken: spoken)
        guard let gust = wind.gust, gust.isFinite else { return ([own], [own]) }
        let (speed, value) = (format.windSpeed(gust), format.windParts(gust).value)
        let gusts = String(
            localized: "Gusts \(format.spokenWindSpeed(gust))", bundle: bundle,
            comment: "Chart readout: speed of wind gusts.")
        return (
            [
                own,
                Phrase(
                    text: String(
                        localized: "Gusts \(speed)", bundle: bundle, comment: "Chart readout: speed of wind gusts."),
                    strong: [speed], spoken: gusts),
            ],
            [
                Phrase(
                    text: String(
                        localized: "Wind \(air), gusts \(value)", bundle: bundle,
                        comment: "Wind speed with its unit and direction, then the speed of gusts without a unit."),
                    strong: [air, value], spoken: "\(spoken), \(gusts)"),
            ])
    }
}
