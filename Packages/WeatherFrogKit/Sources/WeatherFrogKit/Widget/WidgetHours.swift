import Foundation

/// The next hours of a widget: a line through every hour and a column under every second one.
public struct WidgetHours: Sendable, Hashable {
    /// One hour of the line.
    public struct Point: Sendable, Hashable {
        /// Hours after the running one.
        public let offset: Int
        public let temperature: Double
    }

    public struct Column: Sendable, Hashable, Identifiable {
        public let date: Date
        /// Hours after the running one.
        public let offset: Int
        /// The hour of the day at the place. The first column says "Now" instead.
        public let label: String
        /// Empty when the hour itself is missing.
        public let figure: String
        public let showsFigure: Bool
        public let symbolName: String
        public let showsSymbol: Bool
        /// Only when something falls.
        public let chance: String?

        public var id: Int { offset }
        public var isNow: Bool { offset == 0 }
    }

    /// Hours from one column to the next.
    public static let step = 2
    /// A figure longer than this, such as "−14°", needs the room of its neighbour.
    private static let shortFigure = 3
    /// After so many hours a figure is repeated, even when it has not changed.
    private static let repeatAfter = 3 * step

    /// In order. A missing hour leaves a gap.
    public let points: [Point]
    public let columns: [Column]

    /// - Parameters:
    ///   - headline: what the big number shows. The first column repeats it, so that "now" is one temperature.
    ///   - count: how many columns.
    public init(
        hours: [HourForecast], headline: Headline, now: Date, timeZone: TimeZone, count: Int, format: WeatherFormat
    ) {
        let upcoming = LocalHours.upcoming(hours, at: now)
        let calendar = LocalHours.calendar(timeZone)
        let start = upcoming.first { $0.date <= now }?.date ?? calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let byOffset = Dictionary(
            upcoming.map { (Int(($0.date.timeIntervalSince(start) / LocalHours.length).rounded()), $0) },
            uniquingKeysWith: { first, _ in first })
        let last = (count - 1) * Self.step

        points = (0...max(0, last)).compactMap { offset in
            if offset == 0 { return Point(offset: 0, temperature: headline.temperature) }
            return byOffset[offset].map { Point(offset: offset, temperature: $0.temperature) }
        }

        var columns: [Column] = []
        var figure: (text: String, offset: Int)?
        var symbol: String?
        for offset in stride(from: 0, through: last, by: Self.step) {
            let own = byOffset[offset]
            // The hour between two columns must not vanish when it is the wetter one, even without the column's own.
            // `max(by:)` keeps the first of equals, which is the column's own.
            let next = byOffset[offset + 1].flatMap { format.showsRain($0.precipitationAmount) ? $0 : nil }
            let wetter = [own, next].compactMap(\.self).max { $0.precipitationAmount < $1.precipitationAmount }
            guard offset == 0 || wetter != nil else { continue }
            let isOwn = wetter?.date == own?.date
            let name = offset == 0 && isOwn ? headline.symbolName : wetter?.symbolName ?? headline.symbolName
            let temperature = offset == 0 ? headline.temperature : own?.temperature
            let text = temperature.map(format.temperature) ?? ""
            let isTooNear = figure.map { text.count > Self.shortFigure && offset - $0.offset < 2 * Self.step } ?? false
            let isNews = figure.map { text != $0.text } ?? true
            let isDue = figure.map { offset - $0.offset >= Self.repeatAfter } ?? true
            let showsFigure = temperature != nil && (isNews && !isTooNear || isDue)
            let date = own?.date ?? start.addingTimeInterval(Double(offset) * LocalHours.length)
            columns.append(Column(
                date: date, offset: offset, label: HourLabel.text(date, locale: format.locale, timeZone: timeZone),
                figure: text, showsFigure: showsFigure, symbolName: name, showsSymbol: name != symbol,
                chance: wetter.flatMap {
                    format.showsRain($0.precipitationAmount) ? format.percent($0.precipitationChance) : nil
                }))
            if showsFigure { figure = (text, offset) }
            symbol = name
        }
        self.columns = columns
    }

    private init(points: [Point], columns: [Column]) {
        self.points = points
        self.columns = columns
    }

    /// The same with fewer columns. No column depends on a later one.
    public func prefix(_ count: Int) -> WidgetHours {
        let last = (count - 1) * Self.step
        return WidgetHours(points: points.filter { $0.offset <= last }, columns: columns.filter { $0.offset <= last })
    }

    public var isWet: Bool { columns.contains { $0.chance != nil } }
    public var hasLongFigures: Bool { columns.contains { $0.figure.count > Self.shortFigure } }
}

/// An hour as short as the language allows: "9", or "9 AM" on a 12-hour clock.
public enum HourLabel {
    public static func text(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        let calendar = LocalHours.calendar(timeZone)
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let isTwelve = locale.hourCycle == .oneToTwelve || locale.hourCycle == .zeroToEleven
        if minute == 0 {
            return isTwelve
                ? date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone).hour())
                : "\(hour)"
        }
        // Some places are half an hour off. There is no room for "AM" as well.
        let shown = locale.hourCycle == .oneToTwelve ? (hour + 11) % 12 + 1 : isTwelve ? hour % 12 : hour
        return "\(shown):" + (minute < 10 ? "0" : "") + "\(minute)"
    }
}
