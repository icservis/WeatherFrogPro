#if DEBUG
import Foundation

/// Made-up weather of one kind each, so that every sky can be looked at.
/// `sun`, `heat`, `clearNight`, `rain` and `frost` repeat the invented numbers of the approved drawing.
public enum SampleMood: String, CaseIterable, Sendable {
    case sun, heat, clearNight, rain, cloud, fog, frost, frostDay, severe, midnightSun, dryWeek, missingHours
    /// Drizzle that hardly wets: that of today is written as zero, that of the day after tomorrow no hour tells. And
    /// what is measured differs from the forecast of the running hour.
    case faintDrizzle

    /// The time at which the mood looks as it was meant to.
    public var moment: Date {
        switch self {
        case .sun, .missingHours: Self.utc(month: 6, day: 12, hour: 7, minute: 41)
        case .heat: Self.utc(month: 7, day: 24, hour: 13, minute: 41)
        case .clearNight: Self.utc(month: 6, day: 12, hour: 20, minute: 41)
        case .rain: Self.utc(month: 10, day: 16, hour: 7, minute: 41)
        case .cloud: Self.utc(month: 11, day: 3, hour: 12, minute: 41)
        case .fog: Self.utc(month: 11, day: 10, hour: 9, minute: 41)
        case .frost: Self.utc(month: 12, day: 25, hour: 8, minute: 41)
        case .frostDay: Self.utc(month: 1, day: 15, hour: 11, minute: 0)
        case .severe: Self.utc(month: 8, day: 18, hour: 7, minute: 41)
        case .midnightSun: Self.utc(month: 6, day: 21, hour: 21, minute: 41)
        case .dryWeek: Self.utc(month: 4, day: 14, hour: 8, minute: 41)
        case .faintDrizzle: Self.utc(month: 11, day: 20, hour: 8, minute: 41)
        }
    }

    /// The town the mood belongs to, as `-place` names it.
    public var townKey: String {
        switch self {
        case .sun, .clearNight, .rain, .frostDay, .dryWeek, .missingHours, .faintDrizzle: "prague"
        case .heat: "seville"
        case .cloud: "brno"
        case .fog: "reykjavik"
        case .frost, .midnightSun: "longyearbyen"
        case .severe: "tokyo"
        }
    }

    /// A time in 2026.
    private static func utc(month: Int, day: Int, hour: Int, minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let parts = DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)
        // Every part above is a real time, so the fallback only avoids a force unwrap.
        return calendar.date(from: parts) ?? .distantPast
    }
}

extension Forecast {
    /// The weather of one mood: ten days of hours from the running one. The sun rises and sets
    /// as it really does at the place.
    public static func sample(
        _ mood: SampleMood, at place: Coordinate, date: Date, timeZone: TimeZone, lifetime: TimeInterval = 60 * 60
    ) -> Forecast {
        let calendar = LocalHours.calendar(timeZone)
        let runningHour = calendar.dateInterval(of: .hour, for: date)?.start ?? date
        let today = calendar.startOfDay(for: date)
        let pattern = SamplePattern(mood)

        let made = (0..<240).map { index -> (day: Int, clock: Int, hour: HourForecast) in
            let start = runningHour.addingTimeInterval(Double(index) * LocalHours.length)
            let day = LocalHours.days(from: today, to: start, in: calendar)
            let clock = calendar.component(.hour, from: start)
            let isDaylight = SunHeight.degrees(at: start, place: place) >= SunHeight.horizon
            let hour = pattern.hour(index: index, day: day, clock: clock, start: start, isDaylight: isDaylight)
            return (day, clock, hour)
        }
        // The totals are taken before any hour goes missing.
        let days = (0..<(mood == .missingHours ? 6 : 10)).map { day -> DayForecast in
            // From a today that begins at 01:00 the calendar would give every day that start.
            let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: day, to: today) ?? today)
            return pattern.day(
                day, hours: made.filter { $0.day == day }.map(\.hour),
                sun: SunTimes(sampleDay: LocalHours.day(of: start, in: calendar), at: place), start: start)
        }
        let hours = made
            .filter { !(mood == .missingHours && $0.day == 0 && (12..<16).contains($0.clock)) }
            .map(\.hour)

        let first = made[0].hour
        let isDaylight = SunHeight.degrees(at: date, place: place) >= SunHeight.horizon
        let isBrighter = mood == .faintDrizzle
        let condition = isBrighter ? .partlyCloudy : first.condition
        let warmer = isBrighter ? 2.0 : 0
        let current = CurrentWeather(
            date: date, condition: condition, symbolName: condition.sampleSymbol(isDaylight: isDaylight),
            isDaylight: isDaylight, temperature: first.temperature + warmer, feelsLike: first.feelsLike + warmer,
            dewPoint: first.dewPoint, humidity: first.humidity, pressure: first.pressure, cloudCover: first.cloudCover,
            visibility: first.visibility, uvIndex: isDaylight ? pattern.air.uvIndex : 0, wind: first.wind)

        let expires = date.addingTimeInterval(lifetime)
        return Forecast(
            place: place, fetchedAt: date,
            current: Expiring(current, expires: expires), hours: Expiring(hours, expires: expires),
            days: Expiring(days, expires: expires),
            warnings: Expiring(SamplePattern.warnings(mood), expires: expires))
    }
}

/// How one mood's hours and days come about.
private struct SamplePattern {
    /// What holds, or nearly, through the whole forecast.
    struct Air {
        /// How much warmer it feels than it is.
        let feels: Double
        let wind: Double
        let gust: Double
        let direction: Double
        let humidity: Double
        let pressure: Double
        /// While the sun is up.
        let uvIndex: Int
        let visibility: Double
        let dewPoint: Double
    }

    /// The tables of the drawing, one entry a day. Days beyond them repeat them.
    struct Drawn {
        /// The running hour.
        let temperature: Double
        let condition: WeatherCondition
        let high: [Double]
        let low: [Double]
        /// Chance of precipitation in percent, from which the drawing makes everything wet.
        let chance: [Double]
        var isSnow = false
        /// Shifts the wet spells within the day.
        var phase = 0.0
    }

    /// What differs from hour to hour.
    private struct Weather {
        var temperature: Double
        var condition: WeatherCondition
        var chance = 0.05
        var amount = 0.0
        var wind: Double
        var gust: Double
        var direction: Double
        var visibility: Double
    }

    let mood: SampleMood
    let air: Air
    /// `nil` for a mood the drawing does not have.
    let drawn: Drawn?

    init(_ mood: SampleMood) {
        self.mood = mood
        let sunAir = Air(
            feels: 0, wind: 3, gust: 6, direction: 250, humidity: 0.52, pressure: 1019, uvIndex: 5,
            visibility: 24_000, dewPoint: 11)
        let sun = Drawn(
            temperature: 21, condition: .mostlyClear,
            high: [27, 29, 24, 21, 23, 26, 28, 30, 27, 25], low: [13, 15, 16, 12, 11, 13, 15, 17, 16, 14],
            chance: [5, 10, 75, 40, 10, 0, 0, 5, 55, 20])
        func calm(feels: Double = 0, humidity: Double, uvIndex: Int, visibility: Double, dewPoint: Double) -> Air {
            Air(feels: feels, wind: 2, gust: 4, direction: 200, humidity: humidity, pressure: 1018,
                uvIndex: uvIndex, visibility: visibility, dewPoint: dewPoint)
        }

        switch mood {
        case .sun, .missingHours:
            air = sunAir
            drawn = sun
        case .dryWeek:
            air = sunAir
            drawn = Drawn(
                temperature: sun.temperature, condition: sun.condition, high: sun.high, low: sun.low,
                chance: Array(repeating: 0, count: 10))
        case .clearNight:
            air = Air(
                feels: 0, wind: 2, gust: 4, direction: 200, humidity: 0.68, pressure: 1020, uvIndex: 5,
                visibility: 28_000, dewPoint: 10)
            drawn = Drawn(temperature: 16, condition: .clear, high: sun.high, low: sun.low, chance: sun.chance)
        case .heat:
            air = Air(
                feels: 2, wind: 3, gust: 7, direction: 210, humidity: 0.18, pressure: 1012, uvIndex: 9,
                visibility: 30_000, dewPoint: 9)
            drawn = Drawn(
                temperature: 39, condition: .clear,
                high: [40, 41, 39, 37, 36, 38, 39, 40, 38, 36], low: [23, 24, 23, 21, 20, 21, 22, 23, 22, 20],
                chance: [0, 0, 0, 5, 0, 0, 0, 0, 0, 0])
        case .rain:
            air = Air(
                feels: -3, wind: 6, gust: 12, direction: 280, humidity: 0.91, pressure: 1003, uvIndex: 1,
                visibility: 7_000, dewPoint: 8)
            drawn = Drawn(
                temperature: 9, condition: .rain,
                high: [11, 10, 12, 14, 13, 9, 8, 10, 12, 13], low: [6, 5, 7, 8, 7, 4, 2, 3, 6, 7],
                chance: [95, 80, 35, 10, 20, 90, 85, 45, 15, 10], phase: 1.9)
        case .frost:
            air = Air(
                feels: -9, wind: 9, gust: 17, direction: 60, humidity: 0.77, pressure: 998, uvIndex: 0,
                visibility: 2_000, dewPoint: -17)
            drawn = Drawn(
                temperature: -14, condition: .snow,
                high: [-11, -9, -12, -15, -18, -16, -10, -7, -8, -12],
                low: [-17, -14, -19, -22, -25, -21, -16, -12, -13, -18],
                chance: [90, 60, 30, 10, 0, 20, 75, 95, 65, 30], isSnow: true)
        case .cloud:
            air = calm(humidity: 0.75, uvIndex: 1, visibility: 18_000, dewPoint: 8)
            drawn = nil
        case .fog:
            air = calm(humidity: 0.98, uvIndex: 1, visibility: 15_000, dewPoint: 4)
            drawn = nil
        case .frostDay:
            air = calm(feels: -4, humidity: 0.7, uvIndex: 1, visibility: 30_000, dewPoint: -10)
            drawn = nil
        case .severe:
            air = Air(
                feels: 2, wind: 5, gust: 9, direction: 230, humidity: 0.85, pressure: 996, uvIndex: 4,
                visibility: 20_000, dewPoint: 21)
            drawn = nil
        case .faintDrizzle:
            air = calm(humidity: 0.85, uvIndex: 1, visibility: 12_000, dewPoint: 1)
            drawn = nil
        case .midnightSun:
            air = calm(feels: -2, humidity: 0.7, uvIndex: 2, visibility: 30_000, dewPoint: 2)
            drawn = nil
        }
    }

    func hour(index: Int, day: Int, clock: Int, start: Date, isDaylight: Bool) -> HourForecast {
        let weather = drawn.map { drawnWeather($0, index: index, day: day, clock: clock) }
            ?? inventedWeather(index: index, day: day, clock: clock)
        let kind: PrecipitationKind = weather.amount > 0 ? (drawn?.isSnow == true ? .snow : .rain) : .none
        return HourForecast(
            date: start, condition: weather.condition,
            symbolName: weather.condition.sampleSymbol(isDaylight: isDaylight), isDaylight: isDaylight,
            temperature: weather.temperature, feelsLike: weather.temperature + air.feels,
            dewPoint: min(air.dewPoint, weather.temperature), precipitation: kind,
            precipitationChance: weather.chance, precipitationAmount: weather.amount,
            snowfall: kind == .snow ? weather.amount * 10 : 0, humidity: air.humidity, pressure: air.pressure,
            cloudCover: weather.condition.sampleCloudCover, visibility: weather.visibility,
            uvIndex: isDaylight ? air.uvIndex : 0,
            wind: Wind(speed: weather.wind, gust: weather.gust, direction: weather.direction))
    }

    /// The formula of the drawing for hour number `index`, which is in day `day` at `clock` o'clock.
    private func drawnWeather(_ drawn: Drawn, index: Int, day: Int, clock: Int) -> Weather {
        let table = day % drawn.high.count
        let high = drawn.high[table], low = drawn.low[table], dayChance = drawn.chance[table]

        let course = Self.warmth(clock) * 0.5 + 0.5
        var temperature = low + (high - low) * course + sin(Double(index) * 1.7) * 0.4
        if index < 7 {
            temperature = drawn.temperature + (temperature - drawn.temperature) * (Double(index) / 7)
        }

        let wet = dayChance > 30
            ? max(0, sin(Double(clock + day * 5) / 24 * .pi * 3 + drawn.phase))
            : 0
        var chance = Self.roundedHalfUp(dayChance * (wet > 0.15 ? 0.55 + 0.45 * wet : 0.12) / 5) * 5
        var amount = chance > 35 ? Self.tenths(wet * dayChance / 55) : 0
        if index == 0, drawn.condition == .rain || drawn.condition == .snow {
            chance = max(chance, 90)
            amount = max(amount, 1.4)
        }

        let condition: WeatherCondition = if index == 0 {
            drawn.condition
        } else if amount > 0 {
            drawn.isSnow ? .snow : amount > 0.9 ? .rain : .drizzle
        } else if dayChance > 60 {
            .cloudy
        } else if dayChance > 25 {
            .partlyCloudy
        } else {
            index % 5 == 3 ? .mostlyClear : .clear
        }

        let wind = max(1, Self.roundedHalfUp(air.wind + sin(Double(index) / 4) * 1.6))
        return Weather(
            temperature: index == 0 ? drawn.temperature : Self.roundedHalfUp(temperature),
            condition: condition, chance: chance / 100, amount: amount,
            wind: wind, gust: wind + air.gust - air.wind,
            direction: (air.direction + Double(index * 3)).truncatingRemainder(dividingBy: 360),
            visibility: air.visibility)
    }

    /// The course of a day, from -1 at three at night to 1 at three in the afternoon.
    private static func warmth(_ clock: Int) -> Double {
        sin(Double(clock - 9) / 24 * 2 * .pi)
    }

    private func inventedWeather(index: Int, day: Int, clock: Int) -> Weather {
        // The running hour has the mood's own temperature, whatever the time.
        let course = Self.warmth(clock) - Self.warmth(clock - index)
        let drift = [0.0, 1, 2, 1, 0, -1, -2, -1, 0, 1][day % 10]
        var weather = Weather(
            temperature: Self.roundedHalfUp(temperature + swing * course + drift), condition: .clear,
            wind: air.wind, gust: air.gust, direction: air.direction, visibility: air.visibility)
        switch mood {
        case .cloud:
            weather.condition = .cloudy
        case .fog:
            // Long enough for the common clock of the list of moods, 13:41 in Reykjavik.
            if clock < 18 {
                weather.condition = .fog
                weather.visibility = 200
            } else {
                weather.condition = .cloudy
            }
        case .severe:
            // One storm, which starts in the running hour.
            let storm: [(amount: Double, chance: Double)] = [(14, 0.95), (6, 0.8), (2, 0.6)]
            if index < storm.count {
                weather.condition = .thunderstorm
                weather.amount = storm[index].amount
                weather.chance = storm[index].chance
                weather.wind = 17
                weather.gust = 28
            } else {
                weather.condition = .partlyCloudy
            }
        case .faintDrizzle:
            weather.condition = day == 1 || day > 4 ? .partlyCloudy : .cloudy
            let wet: (amount: Double, chance: Double)? = switch (day, clock) {
            case (0, 15): (0.01, 0.2)
            case (2, 14): (0.1, 0.11)
            case (2, 15): (0.1, 0.13)
            case (3, 9..<15): (1.2, 0.8)
            default: nil
            }
            if let wet {
                weather.condition = wet.amount > 1 ? .rain : .drizzle
                (weather.amount, weather.chance) = wet
            }
        default:
            break
        }
        return weather
    }

    /// Of the running hour, in a mood the drawing does not have.
    private var temperature: Double {
        switch mood {
        case .cloud: 12
        case .fog: 4
        case .frostDay: -6
        case .severe: 24
        case .faintDrizzle: 3
        default: 7
        }
    }

    /// Half the way from the night to the afternoon, in degrees.
    private var swing: Double {
        switch mood {
        case .cloud: 3
        case .severe: 4
        default: 2
        }
    }

    /// - Parameter hours: those of this day, from which its totals come.
    func day(_ day: Int, hours: [HourForecast], sun: SunTimes, start: Date) -> DayForecast {
        let sum = hours.reduce(0) { $0 + $1.precipitationAmount }
        let amount = mood == .faintDrizzle && day == 0 ? sum : Self.tenths(sum)
        let condition: WeatherCondition
        let chance: Double
        if let drawn {
            let table = day % drawn.high.count
            condition = Self.drawnCondition(drawn.chance[table], table: table, isSnow: drawn.isSnow)
            chance = drawn.chance[table] / 100
        } else {
            let worst = hours.max { $0.precipitationAmount < $1.precipitationAmount }
            condition = switch mood {
            case .cloud: .cloudy
            case .fog: .fog
            case .severe, .faintDrizzle: worst?.condition ?? .partlyCloudy
            default: .clear
            }
            let highest = hours.map(\.precipitationChance).max() ?? 0
            // Drizzle at some time of the day is likelier than in any one hour.
            chance = mood == .faintDrizzle && (day == 0 || day == 2) ? 0.5 : highest
        }
        let isSnow = drawn?.isSnow == true
        return DayForecast(
            date: start, condition: condition, symbolName: condition.sampleSymbol(isDaylight: sun.noon != nil),
            high: drawn.map { $0.high[day % $0.high.count] } ?? hours.map(\.temperature).max() ?? temperature,
            low: drawn.map { $0.low[day % $0.low.count] } ?? hours.map(\.temperature).min() ?? temperature,
            precipitation: amount > 0 ? (isSnow ? .snow : .rain) : .none,
            precipitationChance: chance, precipitationAmount: amount, snowfall: isSnow ? amount * 10 : 0,
            uvIndex: sun.noon == nil ? 0 : air.uvIndex,
            wind: Wind(
                speed: hours.map(\.wind.speed).max() ?? air.wind,
                gust: hours.compactMap(\.wind.gust).max() ?? air.gust, direction: air.direction),
            sun: sun)
    }

    private static func drawnCondition(_ chance: Double, table: Int, isSnow: Bool) -> WeatherCondition {
        if isSnow { return chance > 60 ? .snow : chance > 25 ? .cloudy : .clear }
        if chance > 80 { return .rain }
        if chance > 50 { return .drizzle }
        if chance > 25 || table % 4 == 3 { return .partlyCloudy }
        return chance > 8 ? .mostlyClear : .clear
    }

    static func warnings(_ mood: SampleMood) -> WarningReport {
        func warning(
            _ summary: String, _ severity: OfficialWarning.Severity, region: String? = "Sample region",
            agency: String = "Sample Weather Service", page: String
        ) -> OfficialWarning? {
            URL(string: "https://example.com/\(page)").map {
                OfficialWarning(agency: agency, summary: summary, region: region, severity: severity, detailsURL: $0)
            }
        }

        let warnings: [OfficialWarning?] = switch mood {
        case .frost:
            [warning("Sample warning: strong wind", .moderate, page: "sample-warning")]
        case .severe:
            [
                warning("Sample warning: violent thunderstorms", .extreme, page: "sample-storm"),
                warning(
                    "Sample warning: heavy rain may flood streets, cellars and underpasses, and small streams "
                        + "may rise quickly. Keep away from water and follow local advice.",
                    .severe, agency: "Sample Flood Office", page: "sample-flood"),
                warning("Sample warning: strong gusts", .minor, region: nil, page: "sample-gusts"),
            ]
        default:
            []
        }
        let found = warnings.compactMap(\.self)
        return WarningReport(coverage: found.isEmpty ? .unsupported : .available, warnings: found)
    }

    /// As JavaScript rounds, in which the drawing is written: a half goes up, below zero too.
    private static func roundedHalfUp(_ value: Double) -> Double { (value + 0.5).rounded(.down) }

    private static func tenths(_ value: Double) -> Double { (value * 10).rounded() / 10 }
}

extension WeatherCondition {
    /// The symbols of the drawing, without ".fill", as WeatherKit sends them.
    fileprivate func sampleSymbol(isDaylight: Bool) -> String {
        switch self {
        case .clear: isDaylight ? "sun.max" : "moon.stars"
        case .mostlyClear, .partlyCloudy: isDaylight ? "cloud.sun" : "cloud.moon"
        case .fog: "cloud.fog"
        case .drizzle: "cloud.drizzle"
        case .rain: "cloud.rain"
        case .snow: "cloud.snow"
        case .thunderstorm: "cloud.bolt.rain"
        default: "cloud"
        }
    }

    fileprivate var sampleCloudCover: Double {
        switch self {
        case .clear: 0.05
        case .mostlyClear: 0.2
        case .partlyCloudy: 0.5
        default: 1
        }
    }
}

extension SunTimes {
    /// The sun of one local day, searched minute by minute. Dawn and dusk are at 6 degrees below the horizon.
    fileprivate init(sampleDay day: DateInterval, at place: Coordinate) {
        // From the minute before the day, so that a crossing right at its start is seen by it and not
        // by the day before.
        let times = (-1..<Int(day.duration / 60)).map { day.start.addingTimeInterval(Double($0) * 60) }
        let heights = times.map { SunHeight.degrees(at: $0, place: place) }
        /// The first minute on the other side of `level`.
        func crossing(_ level: Double, rising: Bool) -> Date? {
            (1..<times.count)
                .first { (heights[$0 - 1] >= level) != rising && (heights[$0] >= level) == rising }
                .map { times[$0] }
        }
        let highest = times.indices.dropFirst().max { heights[$0] < heights[$1] }
        self.init(
            dawn: crossing(-6, rising: true), sunrise: crossing(SunHeight.horizon, rising: true),
            noon: highest.flatMap { heights[$0] >= SunHeight.horizon ? times[$0] : nil },
            sunset: crossing(SunHeight.horizon, rising: false), dusk: crossing(-6, rising: false))
    }
}
#endif
