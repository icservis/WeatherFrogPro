import Foundation

/// The coming hours as a chart and VoiceOver need them.
public struct Meteogram: Sendable, Hashable {
    /// One point of the temperature line, at the start of its hour.
    public struct Point: Sendable, Hashable, Identifiable {
        public let date: Date
        public let hour: HourForecast
        /// Grows after every missing hour. Draw one line per segment, so that none is drawn across a gap.
        public let segment: Int

        public var id: Date { date }
    }

    /// The rain or snow of one hour.
    public struct Bar: Sendable, Hashable {
        public let start: Date
        /// Water equivalent in mm.
        public let amount: Double
        public let kind: PrecipitationKind
    }

    /// The weather and wind every six hours of the local clock.
    public struct Mark: Sendable, Hashable, Identifiable {
        public let date: Date
        public let condition: WeatherCondition
        public let wind: Wind

        public var id: Date { date }
    }

    /// The start of the first hour shown, normally the running one.
    public let start: Date
    public let end: Date
    public let points: [Point]
    public let bars: [Bar]
    /// Dark times inside the chart, in order, neither overlapping nor touching.
    public let nights: [DateInterval]
    public let marks: [Mark]
    /// Local midnights inside the chart, for day lines and day names.
    public let midnights: [Date]

    /// Counted in hours of time, so missing hours do not stretch the chart.
    private static let length = 72.0

    /// `nil` with fewer than two usable hours.
    public init?(
        hours: [HourForecast], days: [DayForecast], timeZone: TimeZone, now: Date
    ) {
        let upcoming = LocalHours.upcoming(hours, at: now).filter(\.temperature.isFinite)
        guard let first = upcoming.first, let last = upcoming.last else { return nil }
        let limit = first.date.addingTimeInterval(Self.length * LocalHours.length)
        let shown = upcoming.filter { $0.date < limit }
        guard shown.count >= 2 else { return nil }

        let calendar = LocalHours.calendar(timeZone)
        let window = DateInterval(start: first.date, end: min(limit, LocalHours.end(of: last)))
        start = window.start
        end = window.end

        var segment = 0
        var previous: Date?
        points = shown.map { hour in
            if let previous, hour.date.timeIntervalSince(previous) > LocalHours.length { segment += 1 }
            previous = hour.date
            return Point(date: hour.date, hour: hour, segment: segment)
        }

        bars = shown
            .filter { $0.precipitationAmount > 0 && $0.precipitationAmount.isFinite }
            .map { Bar(start: $0.date, amount: $0.precipitationAmount, kind: $0.precipitation) }

        marks = shown
            .filter { calendar.component(.hour, from: $0.date).isMultiple(of: 6) }
            .map { Mark(date: $0.date, condition: $0.condition, wind: $0.wind) }

        let localDays = Self.localDays(touching: window, in: calendar)
        midnights = localDays.map(\.start).filter { $0 >= window.start && $0 < window.end }
        nights = Self.nights(
            in: window, localDays: localDays, days: days, hours: LocalHours.ordered(hours), calendar: calendar)
    }

    /// The point of the hour that contains `date`. Before or after the chart it is the first or last
    /// point; inside a gap there is none.
    public func point(at date: Date) -> Point? {
        if date < start { return points.first }
        if date >= end { return points.last }
        return points.last { $0.date <= date && date < $0.date.addingTimeInterval(LocalHours.length) }
    }

    // MARK: Days and nights

    private static func localDays(touching window: DateInterval, in calendar: Calendar) -> [DateInterval] {
        var days: [DateInterval] = []
        var day = LocalHours.day(of: window.start, in: calendar)
        while day.start < window.end {
            days.append(day)
            day = LocalHours.day(of: day.end, in: calendar)
        }
        return days
    }

    /// Night is taken day by day: from the sun's times where the day has both, else from the hours.
    /// Joining the pieces then gives sunset to the next sunrise.
    private static func nights(
        in window: DateInterval, localDays: [DateInterval], days: [DayForecast],
        hours: [HourForecast], calendar: Calendar
    ) -> [DateInterval] {
        let suns = Dictionary(
            days.map { (calendar.startOfDay(for: $0.date), $0.sun) }, uniquingKeysWith: { first, _ in first })
        var pieces: [(start: Date, end: Date)] = []
        for day in localDays {
            if let sun = suns[day.start], let sunrise = sun.sunrise, let sunset = sun.sunset {
                if sunrise < sunset {
                    pieces.append((day.start, min(sunrise, day.end)))
                    pieces.append((max(sunset, day.start), day.end))
                } else {
                    // Around the midnight sun the sun can set just after midnight and rise again.
                    pieces.append((max(sunset, day.start), min(sunrise, day.end)))
                }
            } else {
                for hour in hours where !hour.isDaylight {
                    pieces.append((max(hour.date, day.start), min(LocalHours.end(of: hour), day.end)))
                }
            }
        }

        var nights: [DateInterval] = []
        for piece in pieces.sorted(by: { $0.start < $1.start }) {
            let start = max(piece.start, window.start)
            let end = min(piece.end, window.end)
            guard start < end else { continue }
            if let night = nights.last, start <= night.end {
                nights[nights.count - 1] = DateInterval(start: night.start, end: max(night.end, end))
            } else {
                nights.append(DateInterval(start: start, end: end))
            }
        }
        return nights
    }
}
