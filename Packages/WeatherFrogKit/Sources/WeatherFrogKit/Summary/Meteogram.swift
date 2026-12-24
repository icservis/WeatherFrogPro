import Foundation

/// Everything a chart of the coming hours needs, as plain numbers.
///
/// A chart has only one vertical scale here, so every height is a position from 0 (bottom) to 1 (top):
/// rain grows from the bottom of `rainBand`, temperature moves inside `temperatureBand`.
public struct Meteogram: Sendable, Hashable {
    public static let rainBand: ClosedRange<Double> = 0...0.26
    public static let temperatureBand: ClosedRange<Double> = 0.36...1

    /// One point of the temperature line, at the start of its hour.
    public struct Point: Sendable, Hashable, Identifiable {
        public let date: Date
        public let hour: HourForecast
        public let position: Double
        /// Grows after every missing hour. Draw one line per segment, for example as the series of a
        /// Swift Charts `LineMark`, so that no line is drawn across a gap.
        public let segment: Int

        public var id: Date { date }
    }

    public struct Bar: Sendable, Hashable, Identifiable {
        public let start: Date
        public let end: Date
        /// Water equivalent in mm.
        public let amount: Double
        public let chance: Double
        public let kind: PrecipitationKind
        /// Position of the top of the bar.
        public let height: Double

        public var id: Date { start }
    }

    /// The weather symbols and wind under the chart, every six hours of the local clock.
    public struct Mark: Sendable, Hashable, Identifiable {
        public let date: Date
        public let symbolName: String
        public let condition: WeatherCondition
        public let wind: Wind

        public var id: Date { date }
    }

    public struct TemperatureTick: Sendable, Hashable, Identifiable {
        /// In the chosen `TemperatureUnit`.
        public let value: Int
        public let position: Double

        public var id: Int { value }
    }

    public struct RainTick: Sendable, Hashable, Identifiable {
        /// In the chosen `RainUnit`.
        public let value: Double
        public let position: Double

        public var id: Double { value }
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
    public let temperatureTicks: [TemperatureTick]
    public let rainTicks: [RainTick]

    /// The smallest amount that always reaches the top of the rain band, in mm.
    private static let minimumRainTop = 10.0

    /// `length` is counted in hours of time, so missing hours do not stretch the chart.
    /// `nil` with fewer than two usable hours.
    public init?(
        hours: [HourForecast], days: [DayForecast], timeZone: TimeZone, now: Date,
        unit: TemperatureUnit, rainUnit: RainUnit, length: Int = 72
    ) {
        let upcoming = LocalHours.upcoming(hours, at: now).filter(\.temperature.isFinite)
        guard let first = upcoming.first, let last = upcoming.last else { return nil }
        let limit = first.date.addingTimeInterval(Double(length) * LocalHours.length)
        let shown = upcoming.filter { $0.date < limit }
        guard shown.count >= 2 else { return nil }

        let calendar = LocalHours.calendar(timeZone)
        let window = DateInterval(start: first.date, end: min(limit, LocalHours.end(of: last)))
        start = window.start
        end = window.end

        let scale = Self.temperatureScale(shown.map { unit.value(celsius: $0.temperature) }, unit: unit)
        temperatureTicks = scale.values.map {
            TemperatureTick(value: Int($0.rounded()), position: scale.position($0))
        }
        var segment = 0
        var previous: Date?
        points = shown.map { hour in
            if let previous, hour.date.timeIntervalSince(previous) > LocalHours.length { segment += 1 }
            previous = hour.date
            return Point(
                date: hour.date, hour: hour,
                position: scale.position(unit.value(celsius: hour.temperature)), segment: segment)
        }

        let wet = shown.filter { $0.precipitationAmount > 0 && $0.precipitationAmount.isFinite }
        let top = max(Self.minimumRainTop, wet.map(\.precipitationAmount).max() ?? 0)
        bars = wet.map { hour in
            Bar(
                start: hour.date, end: min(LocalHours.end(of: hour), window.end),
                amount: hour.precipitationAmount, chance: hour.precipitationChance, kind: hour.precipitation,
                height: Self.rainPosition(hour.precipitationAmount, top: top))
        }
        rainTicks = Self.rainTickValues(rainUnit, top: top).map {
            RainTick(value: $0, position: Self.rainPosition($0 * rainUnit.millimetersPerUnit, top: top))
        }

        marks = shown
            .filter { calendar.component(.hour, from: $0.date).isMultiple(of: 6) }
            .map { Mark(date: $0.date, symbolName: $0.symbolName, condition: $0.condition, wind: $0.wind) }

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

    // MARK: Temperature

    private struct Scale {
        /// The tick values, at least two, ascending. Their range is the temperature band.
        let values: [Double]

        func position(_ value: Double) -> Double {
            let low = values.first ?? 0
            let high = values.last ?? 1
            let band = Meteogram.temperatureBand
            let position = band.lowerBound + (value - low) / (high - low) * (band.upperBound - band.lowerBound)
            return min(max(position, band.lowerBound), band.upperBound)
        }
    }

    /// Round ticks that cover all temperatures with the smallest step giving at most six of them.
    private static func temperatureScale(_ temperatures: [Double], unit: TemperatureUnit) -> Scale {
        var low = temperatures.min() ?? 0
        var high = temperatures.max() ?? 0
        if high - low < unit.minimumSpan {
            let middle = (low + high) / 2
            low = middle - unit.minimumSpan / 2
            high = middle + unit.minimumSpan / 2
        }
        // Keeps a value such as 50.000000000000007 °F from asking for one more step.
        let slack = 1e-9
        func ticks(_ step: Double) -> (first: Double, last: Double) {
            (((low + slack) / step).rounded(.down), ((high - slack) / step).rounded(.up))
        }
        let step = [1.0, 2, 5, 10, 20, 50, 100, 200, 500].first { ticks($0).last - ticks($0).first <= 5 } ?? 1000
        let (first, last) = ticks(step)
        return Scale(values: stride(from: first, through: last, by: 1).map { $0 * step })
    }

    // MARK: Rain

    /// Logarithmic, so that drizzle stays visible next to a downpour.
    private static func rainPosition(_ millimeters: Double, top: Double) -> Double {
        let soft = 0.2
        return rainBand.upperBound * log(1 + millimeters / soft) / log(1 + top / soft)
    }

    private static func rainTickValues(_ unit: RainUnit, top: Double) -> [Double] {
        let values: [Double] = switch unit {
        case .millimeters: top > minimumRainTop ? [1, 5, 20, 50, 100] : [1, 5]
        case .inches: [0.05, 0.2, 0.5, 1, 2, 5]
        }
        return values.filter { $0 * unit.millimetersPerUnit <= top }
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
