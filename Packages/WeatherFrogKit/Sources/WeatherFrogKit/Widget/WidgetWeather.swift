import Foundation

/// The weather of one moment as a widget shows it: words and numbers that are ready to be drawn.
public struct WidgetWeather: Sendable, Hashable {
    public struct Day: Sendable, Hashable, Identifiable {
        public let date: Date
        public let name: String
        public let symbolName: String
        public let low: Double
        public let high: Double
        public let lowText: String
        public let highText: String
        /// Only when something falls.
        public let chance: String?

        public var id: Date { date }
    }

    private static let mostColumns = 7
    private static let mostDays = 5

    public let condition: WeatherCondition
    /// The same as on the page of the place.
    public let sky: SkyWeather
    public let scenery: Scenery
    public let temperature: String
    public let spokenTemperature: String
    /// Of today.
    public let high: String?
    public let low: String?
    /// The outlook, precipitation first.
    public let sentences: [String]
    public let hours: WidgetHours
    /// From tomorrow on.
    public let days: [Day]
    /// The gravest one, exactly as it came.
    public let warning: OfficialWarning?

    /// `nil` when nothing unexpired covers the moment.
    public init?(forecast: Forecast, now: Date, timeZone: TimeZone, format: WeatherFormat) {
        guard let forecast = forecast.unexpired(at: now)?.holdingHeadline(at: now, timeZone: timeZone),
              let hours = forecast.hours?.value,
              let headline = forecast.headline(at: now),
              let sky = forecast.skyWeather(at: now, timeZone: timeZone, format: format)
        else { return nil }
        let calendar = LocalHours.calendar(timeZone)
        let days = forecast.signedDays(at: now, timeZone: timeZone, format: format)

        condition = headline.condition
        self.sky = sky
        scenery = Scenery(sky)
        temperature = format.temperature(headline.temperature)
        spokenTemperature = format.spokenTemperature(headline.temperature)
        let today = days.first { calendar.isDate($0.date, inSameDayAs: now) }
        high = today.map { format.temperature($0.high) }
        low = today.map { format.temperature($0.low) }
        sentences = Outlook(hours: hours, days: days, headline: headline, now: now, timeZone: timeZone)?
            .sentences(format) ?? []
        self.hours = WidgetHours(
            hours: forecast.signedHours(at: now, format: format), headline: headline, now: now, timeZone: timeZone,
            count: Self.mostColumns, format: format)

        let tomorrow = LocalHours.day(of: now, in: calendar).end
        self.days = days.filter { $0.date >= tomorrow }.sorted { $0.date < $1.date }.prefix(Self.mostDays).map { day in
            let style = Date.FormatStyle(locale: format.locale, calendar: calendar, timeZone: timeZone)
            let name = day.date.formatted(style.weekday(.abbreviated))
            return Day(
                date: day.date, name: name.prefix(1).uppercased(with: format.locale) + name.dropFirst(),
                symbolName: day.symbolName, low: day.low, high: day.high,
                lowText: format.temperature(day.low), highText: format.temperature(day.high),
                chance: format.showsRain(day.precipitationAmount) ? format.percent(day.precipitationChance) : nil)
        }
        warning = forecast.warnings?.value.gravest
    }
}

extension WarningReport {
    /// Of equals the first. One whose severity is not known counts as less than any other.
    var gravest: OfficialWarning? {
        func rank(_ severity: OfficialWarning.Severity) -> Int {
            switch severity {
            case .extreme: 0
            case .severe: 1
            case .moderate: 2
            case .minor: 3
            case .unknown: 4
            }
        }
        return warnings.min { rank($0.severity) < rank($1.severity) }
    }
}
