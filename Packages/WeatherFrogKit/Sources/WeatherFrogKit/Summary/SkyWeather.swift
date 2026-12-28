import Foundation

/// What a painted sky is told about a moment or a day: its colours, and what stands and falls in it.
///
/// The word beside the sky comes first: a number that contradicts it is moved to the nearest that does not, and a
/// number that is missing is taken from the word. Where the word says nothing either, nothing is painted. Nor does
/// rain or snow fall whose amount the app writes as zero.
public struct SkyWeather: Sendable, Hashable {
    /// What comes down. Drizzle is rain of little strength, freezing rain is rain.
    public enum Fall: String, Sendable, Hashable, CaseIterable {
        case none, rain, sleet, hail, snow
    }

    /// How much of the sky clouds take, in the steps in which a sky gets another picture.
    public enum Cover: Int, Sendable, Hashable, Comparable, CaseIterable {
        /// None, a few small ones, great ones with the blue between them, a cover with holes, a closed one.
        case none, few, some, broken, closed

        /// Where each begins.
        private static let steps = [0, 0.1, 0.3, 0.65, 0.9]

        public init(_ cloud: Double) { self = Self.allCases.last { cloud >= Self.steps[$0.rawValue] } ?? .none }

        /// Up to a little before the next one, so that a word that ends here never gets the picture of the next.
        var range: ClosedRange<Double> {
            Self.steps[rawValue]...(self == .closed ? 1 : Self.steps[rawValue + 1] - 0.01)
        }

        public static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }
    }

    /// On which the colours of words and paper depend, so the light of the sky has to agree with it.
    public var backdrop: Backdrop
    /// How much of the sky clouds cover, from 0 to 1.
    public var cloud: Double
    public var fall: Fall
    /// How strongly it falls, from 0 to 1. Zero only when nothing does. Drizzle ends at 0.25, rain at 0.65.
    public var strength: Double
    /// From 0, clear air, to 1, where nothing is seen ten steps away.
    public var fog: Double
    /// Only in a thunderstorm.
    public var hasLightning: Bool
    /// How the wind drives across the page, with north above: from -1, a storm to the left, to 1. Zero when it is
    /// not known.
    public var wind: Double
    /// Degrees above the horizon, negative below it.
    public var sunHeight: Double
    /// The sun is up. Its height alone tells it, but not against 0: it rises before its middle does.
    public var isDaylight: Bool { sunHeight >= SunHeight.horizon }
    public var cover: Cover { Cover(cloud) }
    /// So thick that no sky is seen through it, nor a cloud.
    public var isFogged: Bool { fog >= 0.45 }
    /// Where the sun stands across the page, as in the graph of the sun: from -1, the east on the left, to 1, the
    /// west on the right.
    public var sunSide: Double

    public init(
        backdrop: Backdrop = .sun, cloud: Double = 0, fall: Fall = .none, strength: Double = 0, fog: Double = 0,
        hasLightning: Bool = false, wind: Double = 0, sunHeight: Double = 45, sunSide: Double = 0
    ) {
        self.backdrop = backdrop
        self.cloud = cloud
        self.fall = fall
        self.strength = strength
        self.fog = fog
        self.hasLightning = hasLightning
        self.wind = wind
        self.sunHeight = sunHeight
        self.sunSide = sunSide
    }

    /// - Parameters:
    ///   - cloudCover: from 0 to 1, `nil` or not a number when it is not known.
    ///   - amount: mm of water in an hour, snow included, or `nil` when it is not known.
    ///   - visibility: in metres, `nil` or not a number when it is not known.
    ///   - isDaylight: as the forecast says it, on which the colours depend. The sun is kept on that side of the
    ///     horizon.
    public init(
        condition: WeatherCondition, temperature: Double, cloudCover: Double?, amount: Double?,
        precipitation: PrecipitationKind = .unknown, visibility: Double?, wind: Wind, isDaylight: Bool,
        at date: Date, place: Coordinate
    ) {
        backdrop = Backdrop(condition: condition, temperature: temperature, isDaylight: isDaylight)
        cloud = condition.cloud.nearest(cloudCover.known)
        let fall = condition.fall(precipitation)
        self.fall = fall
        let measure = amount.known.map { Self.strength(of: $0, asSnow: fall == .snow) }
        strength = condition.strength.nearest(measure)
        fog = condition.fog.nearest(visibility.known.map(Self.fog(seeing:)))
        hasLightning = condition == .thunderstorm
        self.wind = wind.speed.isFinite && wind.direction.isFinite
            ? sin((wind.direction + 180) * .pi / 180) * min(1, max(0, wind.speed) / Self.storm) : 0
        let height = SunHeight.degrees(at: date, place: place)
        sunHeight = isDaylight ? max(height, SunHeight.horizon) : min(height, SunHeight.horizon.nextDown)
        sunSide = SunHeight.west(at: date, place: place)
    }

    /// The weather of a forecast hour, with the sun of any moment in it.
    ///
    /// What is measured in the running hour is told by `Forecast.skyWeather(at:timeZone:format:)`.
    public init(_ hour: HourForecast, at date: Date, place: Coordinate, format: WeatherFormat) {
        self.init(
            condition: hour.condition, temperature: hour.temperature, cloudCover: hour.cloudCover,
            amount: hour.precipitationAmount,
            precipitation: hour.precipitation, visibility: hour.visibility, wind: hour.wind,
            isDaylight: hour.isDaylight, at: date, place: place)
        if hour.condition.mayBeNothing, format.isZero(hour.precipitationAmount) { dry() }
    }

    /// The weather of a whole day, under the sun of its noon. Its clouds are those of its word.
    /// - Parameter day: one of `Forecast.signedDays`, so that word and sky agree.
    public init(_ day: DayForecast, place: Coordinate, format: WeatherFormat) {
        self.init(
            condition: day.condition, temperature: day.high, cloudCover: nil,
            amount: day.precipitationAmount / Self.wetHours, precipitation: day.precipitation, visibility: nil,
            wind: day.wind, isDaylight: true,
            // In the polar night there is none.
            at: day.sun.noon ?? day.date.addingTimeInterval(12 * 3600), place: place)
        if day.condition.mayBeNothing, format.isZero(day.precipitationAmount) { dry() }
    }

    private mutating func dry() {
        fall = .none
        strength = 0
    }

    /// The measured weather.
    /// - Parameter hour: the forecast of the running hour. Nobody measures how much falls, so that comes from there,
    ///   as long as it expects the same to fall.
    public init(_ current: CurrentWeather, hour: HourForecast?, at date: Date, place: Coordinate) {
        let hour = hour.flatMap { hour in
            hour.condition.fall(hour.precipitation) == current.condition.fall(hour.precipitation) ? hour : nil
        }
        self.init(
            condition: current.condition, temperature: current.temperature, cloudCover: current.cloudCover,
            amount: hour?.precipitationAmount,
            precipitation: hour?.precipitation ?? .unknown, visibility: current.visibility, wind: current.wind,
            isDaylight: current.isDaylight, at: date, place: place)
    }

    /// Nobody says for how long it falls on a day. Over so many hours a wet one looks like its wet hours.
    private static let wetHours = 6.0

    /// Wind of this speed, in m/s, blows as hard as can be shown.
    private static let storm = 20.0

    /// Twice as much does not look twice as strong. An hour with 20 mm of rain, or 5 of water in snow, is the most.
    private static func strength(of amount: Double, asSnow: Bool) -> Double {
        log(1 + max(0, amount)) / log(1 + (asSnow ? 5 : 20))
    }

    /// From nothing at 10 km to 1 at 50 m, with half of it at about 700 m.
    private static func fog(seeing metres: Double) -> Double {
        min(1, max(0, log(10_000 / max(1, metres)) / log(10_000 / 50)))
    }
}

extension WeatherFormat {
    /// The app writes this amount as zero. One that is not known is not written at all.
    fileprivate func isZero(_ millimeters: Double) -> Bool { millimeters.isFinite && !showsRain(millimeters) }
}

extension Forecast {
    /// The sky over what the headline says, or over the whole day when nothing is known of now. `nil` when nothing
    /// is known of the day either.
    public func skyWeather(at date: Date, timeZone: TimeZone, format: WeatherFormat) -> SkyWeather? {
        guard let headline = headline(at: date) else {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            return signedDays(at: date, timeZone: timeZone, format: format)
                .first { calendar.isDate($0.date, inSameDayAs: date) }
                .map { SkyWeather($0, place: place, format: format) }
        }
        let isKnown = hours.map { !$0.isExpired(at: date) } ?? false
        let hour = isKnown ? hours?.value.hour(containing: date) : nil
        switch headline.source {
        case .current:
            return current.map { SkyWeather($0.value, hour: hour, at: date, place: place) }
        case .hour:
            return hour.map { SkyWeather($0, at: date, place: place, format: format) }
        }
    }
}

/// What the word for a condition allows, and what it means when nothing else is known.
private struct Allowed {
    let range: ClosedRange<Double>
    let usual: Double

    init(_ range: ClosedRange<Double>, usual: Double? = nil) {
        self.range = range
        self.usual = usual ?? (range.lowerBound + range.upperBound) / 2
    }

    static let nothing = Allowed(0...0)

    /// The cover of a word.
    init(_ cover: SkyWeather.Cover, from first: SkyWeather.Cover? = nil, usual: Double? = nil) {
        self.init((first ?? cover).range.lowerBound...cover.range.upperBound, usual: usual)
    }

    func nearest(_ value: Double?) -> Double {
        min(range.upperBound, max(range.lowerBound, value ?? usual))
    }
}

extension WeatherCondition {
    fileprivate var cloud: Allowed {
        switch self {
        case .clear: Allowed(.none, usual: 0)
        case .mostlyClear: Allowed(.few)
        case .heat: Allowed(.few, from: SkyWeather.Cover.none, usual: 0)
        case .partlyCloudy: Allowed(.some)
        case .mostlyCloudy: Allowed(.broken)
        case .cloudy: Allowed(.closed, usual: 1)
        // These say nothing about clouds.
        case .fog, .haze, .wind, .cold, .unknown: Allowed(0...1, usual: 0)
        // Nothing falls from a clear sky, but the sun may shine into a shower.
        case .drizzle, .rain, .freezingRain, .sleet, .hail, .lightSnow, .snow: Allowed(0.7...1, usual: 1)
        case .heavyRain, .heavySnow, .thunderstorm, .severeStorm: Allowed(0.9...1, usual: 1)
        }
    }

    /// Bands that touch, so that a stronger word never looks weaker.
    fileprivate var strength: Allowed {
        switch self {
        case .drizzle: Allowed(0.05...0.25)
        case .rain: Allowed(0.25...0.65)
        case .heavyRain: Allowed(0.65...1)
        case .freezingRain, .sleet, .hail: Allowed(0.15...1, usual: 0.45)
        case .lightSnow: Allowed(0.1...0.3)
        case .snow: Allowed(0.3...0.65)
        case .heavySnow: Allowed(0.65...1)
        case .thunderstorm: Allowed(0.35...1, usual: 0.7)
        case .severeStorm: Allowed(0.65...1)
        case .clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy, .fog, .haze, .wind, .heat, .cold, .unknown:
            .nothing
        }
    }

    /// Only where the word says it. That little can be seen through rain and snow is their own strength.
    fileprivate var fog: Allowed {
        switch self {
        case .fog: Allowed(0.45...1, usual: 0.7)
        case .haze: Allowed(0.15...0.45)
        default: .nothing
        }
    }

    /// Dry conditions stay dry, whatever kind is expected with them.
    fileprivate func fall(_ kind: PrecipitationKind) -> SkyWeather.Fall {
        switch self {
        case .drizzle, .rain, .heavyRain, .freezingRain: .rain
        case .thunderstorm, .severeStorm: kind == .hail ? .hail : .rain
        case .sleet: .sleet
        case .hail: .hail
        case .lightSnow, .snow, .heavySnow: .snow
        case .clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy, .fog, .haze, .wind, .heat, .cold, .unknown:
            .none
        }
    }
}

extension Double? {
    fileprivate var known: Double? { flatMap { $0.isFinite ? $0 : nil } }
}
