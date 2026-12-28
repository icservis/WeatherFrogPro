import Foundation

/// One plain sentence or two about what comes: first rain or snow, then the temperature.
public struct Outlook: Sendable, Hashable {
    public enum Precipitation: Sendable, Hashable {
        /// Today, or before 06:00 tomorrow when it is 06:00 or later now.
        case stops(Date)
        /// Today, and wet again for a while before the day ends.
        case stopsAndReturns(Date, from: Date, until: Date)
        /// Today, and wet again, with no end known before the day is over.
        case stopsThenReturns(Date, at: Date)
        case stopsTomorrow(Date)
        /// Two to six days ahead.
        case stopsOn(Date)
        /// For a day at least, as far as is known, or for a week.
        case staysWet
        /// The forecast has rain where none is observed. The time is as near as that of `stops`.
        case showersPossible(until: Date)
        /// As `showersPossible`, where the forecast has snow.
        case snowPossible(until: Date)
        /// As near as `stops`.
        case dryUntil(Date)
        case dryUntilTomorrow(Date)
        /// Two to six days ahead.
        case dryUntilDay(Date)
        /// Whole days after today, 1 to 7.
        case dryForDays(Int)
    }

    public enum Temperature: Sendable, Hashable {
        case tomorrow(high: Double)
        case warmest(Date)
        case midnight(Double)
    }

    public let precipitation: Precipitation?
    public let temperature: Temperature?
    public let timeZone: TimeZone

    /// From this chance and this amount on, an hour counts as wet.
    private static let wetChance = 0.3
    private static let wetAmount = 0.1
    /// So many wet hours in a row are enough to say that it stays wet.
    private static let longSpell = 24

    /// `nil` when there is nothing to say.
    public init?(hours: [HourForecast], days: [DayForecast], headline: Headline?, now: Date, timeZone: TimeZone) {
        let calendar = LocalHours.calendar(timeZone)
        // What is known from the running hour on, up to the first missing hour.
        var known: [HourForecast] = []
        for hour in LocalHours.upcoming(hours, at: now) {
            if let last = known.last {
                guard hour.date <= LocalHours.end(of: last) else { break }
            } else {
                guard hour.date <= now else { break }
            }
            known.append(hour)
        }
        precipitation = Self.precipitation(known, days: days, headline: headline, now: now, calendar: calendar)
        temperature = Self.temperature(
            known, allHours: hours, days: days, headline: headline, now: now, calendar: calendar)
        self.timeZone = timeZone
        if precipitation == nil, temperature == nil { return nil }
    }

    // MARK: Rain and snow

    static func isWet(_ hour: HourForecast) -> Bool {
        hour.precipitationChance >= wetChance && hour.precipitationAmount >= wetAmount
    }

    private static func isWet(_ day: DayForecast) -> Bool {
        day.precipitationChance >= wetChance && day.precipitationAmount >= wetAmount
    }

    /// The first dry hour after the wet one at `index`. One dry hour does not end a spell,
    /// so the hour after it has to be known and dry too.
    private static func stop(after index: Int, in hours: [HourForecast]) -> Int? {
        hours.indices.dropLast().dropFirst(index + 1).first { !isWet(hours[$0]) && !isWet(hours[$0 + 1]) }
    }

    /// `known` starts with the running hour and has no gaps.
    private static func precipitation(
        _ known: [HourForecast], days: [DayForecast], headline: Headline?, now: Date, calendar: Calendar
    ) -> Precipitation? {
        guard let running = known.first else { return nil }
        // An hour can have rain as its condition and stay under the thresholds, so this asks either source.
        let headlineFalls = headline.map { Falling($0.condition) != .none } ?? false
        // Only an observation can say that the forecast's rain is not there, and `.unknown` says nothing.
        var observedDry = false
        if let headline, case .current = headline.source {
            observedDry = !headlineFalls && headline.condition != .unknown
        }

        func daysAhead(_ date: Date) -> Int { LocalHours.days(from: now, to: date, in: calendar) }
        /// Near enough to be named by the time alone. Before 06:00 a time of the coming night would be
        /// read as one of this night.
        func isSoon(_ date: Date) -> Bool {
            daysAhead(date) == 0 || daysAhead(date) == 1
                && calendar.component(.hour, from: date) < 6 && calendar.component(.hour, from: now) >= 6
        }

        if isWet(running) {
            let stopIndex = stop(after: 0, in: known)
            if observedDry {
                guard let stopIndex, isSoon(known[stopIndex].date) else { return nil }
                let until = known[stopIndex].date
                return Falling(running.condition) == .snow
                    ? .snowPossible(until: until) : .showersPossible(until: until)
            }
            guard let stopIndex else {
                return known.count >= longSpell && known.last.map(isWet) == true ? .staysWet : nil
            }
            let stops = known[stopIndex].date
            guard isSoon(stops) else {
                return switch daysAhead(stops) {
                case 1: .stopsTomorrow(stops)
                case 2...6: .stopsOn(stops)
                // A weekday a week or more away would be read as this week's.
                default: .staysWet
                }
            }
            // Rain that returns is only worth telling within today.
            guard daysAhead(stops) == 0,
                  let back = known.indices.dropFirst(stopIndex + 1).first(where: { isWet(known[$0]) }),
                  daysAhead(known[back].date) == 0
            else { return .stops(stops) }
            let dayEnd = LocalHours.day(of: now, in: calendar).end
            if let end = stop(after: back, in: known), known[end].date <= dayEnd, isSoon(known[end].date) {
                return .stopsAndReturns(stops, from: known[back].date, until: known[end].date)
            }
            return .stopsThenReturns(stops, at: known[back].date)
        }

        if headlineFalls { return nil }
        let wet = known.first(where: isWet)
        let knownEnd = LocalHours.end(of: known[known.count - 1])
        // Rain that no hour tells, only its day as a whole. The value of today counts what fell already.
        let wetDay = days.filter { isWet($0) && daysAhead($0.date) > 0 }
            .map { LocalHours.day(of: $0.date, in: calendar) }
            .filter { $0.start <= knownEnd }
            .min { $0.start < $1.start }
        let untold = wetDay.flatMap { day in wet.map { $0.date < day.end } == true ? nil : day.start }
        if untold == nil, let wet, isSoon(wet.date) { return .dryUntil(wet.date) }
        if let date = untold ?? wet?.date {
            switch daysAhead(date) {
            case 1: return .dryUntilTomorrow(date)
            case 2...6: return .dryUntilDay(date)
            default: break
            }
        }
        // How many whole days after today are known to stay dry.
        var day = LocalHours.day(of: now, in: calendar)
        var count = 0
        while count < 7 {
            day = LocalHours.day(of: day.end, in: calendar)
            guard day.end <= knownEnd, wet.map({ $0.date >= day.end }) ?? true,
                  wetDay.map({ $0.start >= day.end }) ?? true else { break }
            count += 1
        }
        return count > 0 ? .dryForDays(count) : nil
    }

    // MARK: Temperature

    private static func temperature(
        _ known: [HourForecast], allHours: [HourForecast], days: [DayForecast], headline: Headline?,
        now: Date, calendar: Calendar
    ) -> Temperature? {
        let today = LocalHours.day(of: now, in: calendar)
        if calendar.component(.hour, from: now) >= 18 {
            let tomorrow = LocalHours.day(of: today.end, in: calendar)
            func isTomorrow(_ date: Date) -> Bool { date >= tomorrow.start && date < tomorrow.end }
            if let day = days.first(where: { isTomorrow($0.date) }) { return .tomorrow(high: day.high) }
            let hours = LocalHours.ordered(allHours).filter { isTomorrow($0.date) }
            // Without a gap from the first hour of the day to its end, however long the day is.
            guard let first = hours.first, first.date < tomorrow.start.addingTimeInterval(LocalHours.length),
                  let last = hours.last, LocalHours.end(of: last) >= tomorrow.end,
                  zip(hours, hours.dropFirst()).allSatisfy({ $1.date <= LocalHours.end(of: $0) }),
                  let high = hours.map(\.temperature).max()
            else { return nil }
            return .tomorrow(high: high)
        }
        let rest = known.prefix { $0.date < today.end }
        guard let running = rest.first, let last = rest.last, LocalHours.end(of: last) >= today.end
        else { return nil }
        // `max(by:)` keeps the first of equals.
        let warmest = rest.dropFirst().max { $0.temperature < $1.temperature }
        // In whole degrees, as they are shown.
        let current = (headline?.temperature ?? running.temperature).rounded()
        if let warmest, warmest.temperature.rounded() - current > 2 {
            return .warmest(warmest.date)
        }
        // The hour of midnight itself, where one begins there.
        return .midnight((known.first { $0.date == today.end } ?? last).temperature)
    }
}
