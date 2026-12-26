import Foundation

/// Morning, day or evening of one local day, boiled down to what fits in one row.
public struct DayPart: Sendable, Hashable, Identifiable {
    public enum Name: String, Sendable, Hashable, Codable, CaseIterable {
        /// 06:00 to 10:00.
        case morning
        /// 10:00 to 18:00.
        case day
        /// 18:00 to midnight.
        case evening

        /// Local clock hours in which an hour of this part starts.
        public var clockHours: Range<Int> {
            switch self {
            case .morning: 6..<10
            case .day: 10..<18
            case .evening: 18..<24
            }
        }
    }

    public let name: Name
    public let temperature: Double
    public let condition: WeatherCondition
    public let symbolName: String
    public let precipitation: PrecipitationKind
    /// The highest chance of any hour.
    public let precipitationChance: Double
    /// Sum over the hours, water equivalent in mm.
    public let precipitationAmount: Double
    /// Sum over the hours, depth of new snow in mm.
    public let snowfall: Double
    /// How many hours went into this part. Fewer than usual when some are over or missing.
    public let hours: Int

    public var id: Name { name }

    /// From this chance on, a wet hour decides the symbol, so that a wet spell is not hidden.
    private static let wetChance = 0.4

    /// The parts of the day around `day`, in order. A part without hours left is not listed.
    public static func parts(of day: Date, hours: [HourForecast], timeZone: TimeZone, now: Date) -> [DayPart] {
        let calendar = LocalHours.calendar(timeZone)
        let today = Self.hours(of: day, in: hours, timeZone: timeZone, now: now)
        return Name.allCases.compactMap { name in
            DayPart(name: name, hours: today.filter {
                name.clockHours.contains(calendar.component(.hour, from: $0.date))
            })
        }
    }

    /// The hours of the whole local day around `day`, without those already over.
    public static func hours(of day: Date, in hours: [HourForecast], timeZone: TimeZone, now: Date) -> [HourForecast] {
        let interval = LocalHours.day(of: day, in: LocalHours.calendar(timeZone))
        return LocalHours.upcoming(hours, at: now).filter { $0.date >= interval.start && $0.date < interval.end }
    }

    private init?(name: Name, hours: [HourForecast]) {
        guard !hours.isEmpty else { return nil }
        let middle = hours[hours.count / 2]
        let chance = hours.map(\.precipitationChance).max() ?? 0
        // `max(by:)` replaces its pick only for a strictly larger one, so of two equals the earlier stays.
        let wettest = hours
            .filter { $0.precipitationAmount > 0 }
            .max { ($0.precipitationAmount, $0.precipitationChance) < ($1.precipitationAmount, $1.precipitationChance) }
        let wet = chance >= Self.wetChance ? wettest : nil

        self.name = name
        temperature = middle.temperature
        condition = (wet ?? middle).condition
        symbolName = (wet ?? middle).symbolName
        precipitation = wet?.precipitation ?? .none
        precipitationChance = chance
        precipitationAmount = hours.reduce(0) { $0 + $1.precipitationAmount }
        snowfall = hours.reduce(0) { $0 + $1.snowfall }
        self.hours = hours.count
    }
}
