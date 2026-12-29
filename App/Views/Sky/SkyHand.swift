import Foundation
import WeatherFrogKit

/// The weather set by hand, for pictures: `-skyWeather "word:partlyCloudy,degrees:2"`.
///
/// Two of the names change the sample forecast itself, so that the words, the number and the colours of the page
/// agree with the sky: `word`, a `WeatherCondition`, for now and the next three hours, and `degrees`, now, with the
/// other hours and days moved along. `amount` is the mm of water in each of these hours.
///
/// The others change only what the sky is told: `cloud`, `strength` and `fog` from 0 to 1, `fall` with none, rain,
/// sleet, hail or snow, `storm` 1 for lightning, `wind` and `side` from -1 to 1, `sun` in degrees.
struct SkyHand: Sendable, Hashable {
    var word: WeatherCondition?
    var fall: SkyWeather.Fall?
    private var numbers: [String: Double] = [:]

    private static let names: Set = [
        "degrees", "amount", "cloud", "strength", "fog", "storm", "wind", "side", "sun",
    ]

    /// `nil` when any part of it is not understood, so that a slip does not pass for a picture.
    init?(_ text: String) {
        for part in text.split(separator: ",") {
            let pair = part.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2 else { return nil }
            switch pair[0] {
            case "word":
                guard let word = WeatherCondition(rawValue: pair[1]) else { return nil }
                self.word = word
            case "fall":
                guard let fall = SkyWeather.Fall(rawValue: pair[1]) else { return nil }
                self.fall = fall
            default:
                guard Self.names.contains(pair[0]), let number = Double(pair[1]), number.isFinite else { return nil }
                numbers[pair[0]] = number
            }
        }
    }

    static let asked: SkyHand? = {
        #if SAMPLE_WEATHER
        guard let text = UserDefaults.standard.string(forKey: "skyWeather") else { return nil }
        guard let hand = SkyHand(text) else { fatalError("-skyWeather is not understood: \(text)") }
        return hand
        #else
        nil
        #endif
    }()

    func applied(to weather: SkyWeather) -> SkyWeather {
        var weather = weather
        if let cloud = numbers["cloud"] { weather.cloud = cloud }
        if let fall {
            weather.fall = fall
            if fall == .none { weather.strength = 0 }
        }
        if let strength = numbers["strength"] { weather.strength = strength }
        if let fog = numbers["fog"] { weather.fog = fog }
        if let storm = numbers["storm"] { weather.hasLightning = storm > 0 }
        if let wind = numbers["wind"] { weather.wind = wind }
        if let side = numbers["side"] { weather.sunSide = side }
        if let sun = numbers["sun"] { weather.sunHeight = sun }
        return weather
    }

    /// Whether the forecast itself is another one.
    var changesForecast: Bool { word != nil || numbers["degrees"] != nil || numbers["amount"] != nil }

    /// - Parameter hours: so many of them get the word, from the running one on.
    func applied(to forecast: Forecast, hours count: Double = 4) -> Forecast {
        guard changesForecast, let running = forecast.hours?.value.first else { return forecast }
        let warmer = numbers["degrees"].map { $0 - (forecast.current?.value.temperature ?? running.temperature) } ?? 0
        let changed = running.date.addingTimeInterval(count * 3600)
        return Forecast(
            place: forecast.place, fetchedAt: forecast.fetchedAt,
            current: forecast.current.map { Expiring(applied(to: $0.value, warmer: warmer), expires: $0.expires) },
            hours: forecast.hours.map { hours in
                Expiring(
                    hours.value.map { applied(to: $0, warmer: warmer, isChanged: $0.date < changed) },
                    expires: hours.expires)
            },
            days: forecast.days.map { days in
                Expiring(days.value.map { applied(to: $0, warmer: warmer) }, expires: days.expires)
            },
            warnings: forecast.warnings)
    }

    private func applied(to now: CurrentWeather, warmer: Double) -> CurrentWeather {
        let word = word ?? now.condition
        return CurrentWeather(
            date: now.date, condition: word, symbolName: symbol(now.symbolName, isDaylight: now.isDaylight),
            isDaylight: now.isDaylight, temperature: now.temperature + warmer, feelsLike: now.feelsLike + warmer,
            dewPoint: now.dewPoint, humidity: now.humidity, pressure: now.pressure,
            cloudCover: self.word == nil ? now.cloudCover : Self.cover(word),
            visibility: self.word == nil ? now.visibility : Self.sight(word), uvIndex: now.uvIndex, wind: now.wind)
    }

    private func applied(to hour: HourForecast, warmer: Double, isChanged: Bool) -> HourForecast {
        let word = isChanged ? word : nil
        let isWet = word.map { Falling($0) != .none }
        let amount = isChanged ? numbers["amount"] : nil
        return HourForecast(
            date: hour.date, condition: word ?? hour.condition,
            symbolName: isChanged ? symbol(hour.symbolName, isDaylight: hour.isDaylight) : hour.symbolName,
            isDaylight: hour.isDaylight, temperature: hour.temperature + warmer, feelsLike: hour.feelsLike + warmer,
            dewPoint: hour.dewPoint,
            precipitation: isWet.map { $0 ? (Falling(word ?? .clear) == .snow ? .snow : .rain) : .none }
                ?? hour.precipitation,
            precipitationChance: isWet.map { $0 ? 0.9 : 0 } ?? hour.precipitationChance,
            precipitationAmount: isWet.map { $0 ? amount ?? 1.4 : 0 } ?? amount ?? hour.precipitationAmount,
            snowfall: hour.snowfall, humidity: hour.humidity, pressure: hour.pressure,
            cloudCover: word.map(Self.cover) ?? hour.cloudCover, visibility: word.map(Self.sight) ?? hour.visibility,
            uvIndex: hour.uvIndex, wind: hour.wind)
    }

    /// What usually belongs to a word. It must be a number, or the forecast cannot be stored.
    private static func cover(_ word: WeatherCondition) -> Double {
        switch word {
        case .clear, .heat, .fog, .haze, .wind, .cold, .unknown: 0
        case .mostlyClear: 0.2
        case .partlyCloudy: 0.475
        case .mostlyCloudy: 0.775
        default: 1
        }
    }

    /// In metres, where the fog of a word is half way between its least and its most.
    private static func sight(_ word: WeatherCondition) -> Double {
        switch word {
        case .fog: 245
        case .haze: 2_040
        default: 20_000
        }
    }

    private func applied(to day: DayForecast, warmer: Double) -> DayForecast {
        DayForecast(
            date: day.date, condition: day.condition, symbolName: day.symbolName, high: day.high + warmer,
            low: day.low + warmer, precipitation: day.precipitation, precipitationChance: day.precipitationChance,
            precipitationAmount: day.precipitationAmount, snowfall: day.snowfall, uvIndex: day.uvIndex, wind: day.wind,
            sun: day.sun)
    }

    private func symbol(_ usual: String, isDaylight: Bool) -> String {
        switch word {
        case nil: usual
        case .clear: isDaylight ? "sun.max" : "moon.stars"
        case .mostlyClear, .partlyCloudy: isDaylight ? "cloud.sun" : "cloud.moon"
        case .fog, .haze: "cloud.fog"
        case .drizzle: "cloud.drizzle"
        case .rain, .freezingRain: "cloud.rain"
        case .heavyRain: "cloud.heavyrain"
        case .sleet: "cloud.sleet"
        case .hail: "cloud.hail"
        case .lightSnow, .snow, .heavySnow: "cloud.snow"
        case .thunderstorm, .severeStorm: "cloud.bolt.rain"
        default: "cloud"
        }
    }
}

#if SAMPLE_WEATHER
/// Sample weather with what `-skyWeather` changes in it.
struct SkyHandSource<Source: WeatherSource>: WeatherSource {
    let source: Source

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        let forecast = try await source.forecast(at: place)
        return SkyHand.asked?.applied(to: forecast) ?? forecast
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { try await source.credit() }
}
#endif
