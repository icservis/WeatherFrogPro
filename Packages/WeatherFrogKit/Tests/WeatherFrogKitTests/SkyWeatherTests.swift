import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct SkyWeatherTests {
    private let zone: TestZone
    private let noon: Date
    private let prague: Coordinate

    init() throws {
        zone = try TestZone("Europe/Prague")
        noon = try zone.at(6, 10, 13)
        prague = try Places.prague()
    }

    private func made(
        _ condition: WeatherCondition, cloud: Double? = nil, amount: Double? = nil,
        kind: PrecipitationKind = .unknown, visibility: Double? = nil,
        wind: Wind = Wind(speed: 0, gust: nil, direction: 0), isDaylight: Bool = true, at date: Date? = nil
    ) -> SkyWeather {
        SkyWeather(
            condition: condition, temperature: 15, cloudCover: cloud, amount: amount, precipitation: kind,
            visibility: visibility,
            wind: wind, isDaylight: isDaylight, at: date ?? noon, place: prague)
    }

    @Test(arguments: WeatherCondition.allCases)
    func everythingStaysInItsMeasure(condition: WeatherCondition) {
        for value in [nil, Double.nan, -.infinity, -3, 0, 0.5, 1, 40, 1e9, .infinity] {
            let sky = made(
                condition, cloud: value, amount: value, visibility: value,
                wind: Wind(speed: value ?? .nan, gust: nil, direction: value ?? .nan))
            #expect((0...1).contains(sky.cloud))
            #expect((0...1).contains(sky.strength))
            #expect((0...1).contains(sky.fog))
            #expect((-1...1).contains(sky.wind))
            #expect((sky.fall == .none) == (sky.strength == 0))
        }
    }

    @Test(arguments: WeatherCondition.allCases)
    func whatFallsIsWhatTheOldSkyLetsFall(condition: WeatherCondition) {
        #expect(Scenery(made(condition)) == Scenery(condition: condition, temperature: 15, isDaylight: true))
    }

    @Test(arguments: WeatherCondition.allCases)
    func lightningOnlyInAThunderstorm(condition: WeatherCondition) {
        #expect(made(condition).hasLightning == (condition == .thunderstorm))
    }

    @Test(arguments: WeatherCondition.allCases)
    func fogOnlyWhereTheWordSaysIt(condition: WeatherCondition) {
        #expect((made(condition, visibility: 60).fog > 0) == [.fog, .haze].contains(condition))
    }

    /// Condition, the least and the most cloud, and the cloud without a number.
    @Test(arguments: [
        (WeatherCondition.clear, 0.0, 0.09, 0.0), (.mostlyClear, 0.1, 0.29, 0.195), (.partlyCloudy, 0.3, 0.64, 0.47),
        (.mostlyCloudy, 0.65, 0.89, 0.77), (.cloudy, 0.9, 1, 1), (.fog, 0, 1, 0), (.haze, 0, 1, 0), (.wind, 0, 1, 0),
        (.cold, 0, 1, 0), (.unknown, 0, 1, 0), (.heat, 0, 0.29, 0), (.drizzle, 0.7, 1, 1), (.rain, 0.7, 1, 1),
        (.heavyRain, 0.9, 1, 1), (.freezingRain, 0.7, 1, 1), (.sleet, 0.7, 1, 1), (.hail, 0.7, 1, 1),
        (.lightSnow, 0.7, 1, 1), (.snow, 0.7, 1, 1), (.heavySnow, 0.9, 1, 1), (.thunderstorm, 0.9, 1, 1),
        (.severeStorm, 0.9, 1, 1),
    ])
    func cloudAgreesWithTheWord(condition: WeatherCondition, least: Double, most: Double, usual: Double) {
        #expect(made(condition, cloud: 0).cloud == least)
        #expect(abs(made(condition, cloud: 1).cloud - most) < 1e-9)
        #expect(abs(made(condition).cloud - usual) < 1e-9)
        #expect(made(condition, cloud: (least + most) / 2).cloud == (least + most) / 2)
    }

    /// Whatever is measured beside it, a word about clouds has one picture, and no two have the same.
    @Test func everyWordAboutCloudsHasItsOwnPicture() {
        let words = [WeatherCondition.clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy]
        for (word, cover) in zip(words, SkyWeather.Cover.allCases) {
            for cloud in [nil, 0, 0.09, 0.1, 0.3, 0.5, 0.65, 0.9, 1] {
                #expect(made(word, cloud: cloud).cover == cover)
            }
        }
        #expect([0, 0.0999, 0.1, 0.3, 0.65, 0.9, 1].map { SkyWeather.Cover($0).rawValue } == [0, 0, 1, 2, 3, 4, 4])
        #expect(made(.heat, cloud: 1).cover == .few)
    }

    @Test func theMoreFallsTheStrongerItLooks() {
        let rain = [0, 0.3, 1, 2.5, 7, 15, 40].map { made(.rain, amount: $0).strength }
        #expect(rain == rain.sorted())
        #expect(rain.first == 0.25)
        #expect(rain.last == 0.65)
        // The same water makes more of snow.
        #expect(made(.snow, amount: 2).strength > made(.rain, amount: 2).strength)
    }

    @Test(arguments: [0, 0.2, 1, 5, 30, nil] as [Double?])
    func aStrongerWordNeverLooksWeaker(amount: Double?) {
        let rain = [WeatherCondition.drizzle, .rain, .heavyRain].map { made($0, amount: amount).strength }
        let snow = [WeatherCondition.lightSnow, .snow, .heavySnow].map { made($0, amount: amount).strength }
        #expect(rain == rain.sorted())
        #expect(snow == snow.sorted())
        #expect(rain[0] <= 0.25)
    }

    @Test func hailInAStormOnlyWhenItIsExpected() {
        #expect(made(.thunderstorm, kind: .hail).fall == .hail)
        #expect(made(.thunderstorm, kind: .mixed).fall == .rain)
        #expect(made(.cloudy, amount: 4, kind: .rain).fall == .none)
    }

    @Test func theLessIsSeenTheThickerTheFog() {
        let fog = [5000, 900, 200, 40].map { made(.fog, visibility: $0).fog }
        #expect(fog == fog.sorted())
        #expect(fog.first == 0.45)
        #expect(fog.last == 1)
        #expect(made(.fog).fog == 0.7)
        #expect(made(.haze, visibility: 40).fog == 0.45)
    }

    @Test func windBlowsAwayFromWhereItComes() {
        func push(_ speed: Double, _ direction: Double) -> Double {
            made(.wind, wind: Wind(speed: speed, gust: nil, direction: direction)).wind
        }
        #expect(abs(push(10, 270) - 0.5) < 1e-9)
        #expect(abs(push(10, 90) + 0.5) < 1e-9)
        #expect(abs(push(10, 0)) < 1e-9)
        #expect(abs(push(60, 270) - 1) < 1e-9)
        #expect(push(.nan, 270) == 0)
    }

    @Test func theSunCrossesFromLeftToRight() throws {
        let sides = try [8, 10, 13, 16, 18].map { made(.clear, at: try zone.at(6, 10, $0)).sunSide }
        #expect(sides == sides.sorted())
        #expect(sides[0] < -0.8)
        #expect(abs(sides[2]) < 0.1)
        #expect(sides[4] > 0.8)
        #expect(try made(.clear, at: zone.at(6, 10, 13)).sunHeight > 60)
    }

    /// The forecast's own word for day and night picks the colours, a minute or two beside ours.
    @Test func theSunIsOnTheSideOfTheHorizonThatTheForecastSays() throws {
        #expect(made(.clear, isDaylight: false).sunHeight < SunHeight.horizon)
        #expect(!made(.clear, isDaylight: false).isDaylight)
        #expect(try made(.clear, at: zone.at(6, 10, 1)).isDaylight)
        #expect(try made(.clear, at: zone.at(6, 10, 1)).sunHeight == SunHeight.horizon)
        #expect(try made(.clear, isDaylight: false, at: zone.at(6, 10, 1)).sunHeight < -10)
    }

    // MARK: Out of a forecast

    private func forecast(
        _ now: WeatherCondition, cloud: Double = 0.95, hour: WeatherCondition, amount: Double,
        currentFor: TimeInterval = 600, hoursFor: TimeInterval = 7200
    ) -> Forecast {
        let current = CurrentWeather(
            date: noon, condition: now, symbolName: "cloud", isDaylight: true, temperature: 4, feelsLike: 1,
            dewPoint: 2, humidity: 0.9, pressure: 999, cloudCover: cloud, visibility: 5000, uvIndex: 0,
            wind: Wind(speed: 8, gust: 12, direction: 200))
        let hours = madeHours(from: noon, count: 3) { madeHour($1, condition: hour, kind: .rain, amount: amount) }
        return Forecast(
            place: prague, fetchedAt: noon, current: Expiring(current, expires: noon.addingTimeInterval(currentFor)),
            hours: Expiring(hours, expires: noon.addingTimeInterval(hoursFor)), days: nil, warnings: nil)
    }

    @Test func whatIsMeasuredWithTheAmountOfTheRunningHour() throws {
        let sky = try #require(forecast(.rain, hour: .rain, amount: 5).sky(at: noon, in: zone))
        #expect(sky.cloud == 0.95)
        #expect(sky.strength == made(.rain, amount: 5).strength)
    }

    /// A dry hour says nothing about the rain that is there.
    @Test func anHourThatExpectsSomethingElseIsNotAsked() throws {
        let sky = try #require(forecast(.rain, hour: .cloudy, amount: 0).sky(at: noon, in: zone))
        #expect(sky.strength == made(.rain).strength)
        #expect(try #require(forecast(.cloudy, hour: .rain, amount: 5).sky(at: noon, in: zone)).fall == .none)
    }

    @Test func theHourTakesOverAndNothingIsShownForLonger() throws {
        let made = forecast(.cloudy, hour: .rain, amount: 5)
        #expect(try #require(made.sky(at: noon.addingTimeInterval(599), in: zone)).fall == .none)
        #expect(try #require(made.sky(at: noon.addingTimeInterval(600), in: zone)).fall == .rain)
        #expect(made.sky(at: noon.addingTimeInterval(7200), in: zone) == nil)
    }

    // MARK: Written as zero

    private func day(
        _ condition: WeatherCondition, amount: Double, high: Double = 12, sun: Date? = nil
    ) throws -> DayForecast {
        DayForecast(
            date: try zone.at(6, 10), condition: condition, symbolName: "cloud", high: high, low: 5,
            precipitation: .rain, precipitationChance: 0.5, precipitationAmount: amount, snowfall: 0, uvIndex: 2,
            wind: Wind(speed: 10, gust: nil, direction: 270),
            sun: SunTimes(dawn: nil, sunrise: nil, noon: sun, sunset: nil, dusk: nil))
    }

    /// Its row says nothing of water then.
    @Test(arguments: [WeatherCondition.drizzle, .rain, .heavyRain, .lightSnow, .snow, .heavySnow])
    func nothingFallsThatIsWrittenAsZero(condition: WeatherCondition) throws {
        for (amount, rain, isWet) in [
            (0, .millimeters, false), (0.049, .millimeters, false), (0.05, .millimeters, true), (0.1, .inches, false),
            (0.2, .inches, true), (.nan, .millimeters, true),
        ] as [(Double, RainChoice, Bool)] {
            let format = WeatherFormat(choices: UnitChoices(rain: rain), locale: Locale(identifier: "en_GB"))
            let hour = SkyWeather(
                madeHour(noon, condition: condition, amount: amount), at: noon, place: prague, format: format)
            let day = SkyWeather(try day(condition, amount: amount), place: prague, format: format)
            for sky in [hour, day] {
                #expect((sky.fall != .none) == isWet, "\(amount) \(rain)")
                #expect((sky.strength > 0) == isWet)
                #expect(sky.cloud >= 0.7)
                #expect((Scenery(sky).falling != .none) == isWet)
            }
        }
    }

    /// Their signs stay too, see `DaySign`.
    @Test(arguments: [WeatherCondition.hail, .sleet, .freezingRain, .thunderstorm, .severeStorm])
    func stormsHailAndIceFallWithoutAnAmount(condition: WeatherCondition) {
        let hour = madeHour(noon, condition: condition, amount: 0)
        #expect(SkyWeather(hour, at: noon, place: prague, format: Self.format).fall != .none)
    }

    // MARK: A whole day

    private static let format = WeatherFormat(locale: Locale(identifier: "en_GB"))

    @Test func aDayStandsUnderTheSunOfItsNoon() throws {
        let known = SkyWeather(try day(.partlyCloudy, amount: 0, sun: noon), place: prague, format: Self.format)
        #expect(known == made(.partlyCloudy, wind: Wind(speed: 10, gust: nil, direction: 270)))
        // Without one it is high all the same.
        let other = SkyWeather(try day(.clear, amount: 0), place: prague, format: Self.format)
        #expect(other.sunHeight > 55 && abs(other.sunSide) < 0.5)
    }

    /// A whole day is never night. With the high below zero the low is below it too.
    @Test func aDayIsFrostOnlyWhenTheHighIsBelowZero() throws {
        func sky(_ condition: WeatherCondition, high: Double) throws -> Backdrop {
            SkyWeather(try day(condition, amount: 2, high: high), place: prague, format: Self.format).backdrop
        }
        #expect(try sky(.clear, high: 3) == .sun)
        #expect(try sky(.clear, high: -1) == .frost)
        #expect(try sky(.snow, high: -1) == .frost)
        #expect(try sky(.snow, high: 1) == .rain)
    }

    @Test func theMoreFallsOnADayTheStrongerItLooks() throws {
        let rain = try [0.5, 3, 12, 25, 60].map {
            SkyWeather(try day(.rain, amount: $0), place: prague, format: Self.format).strength
        }
        #expect(rain == rain.sorted())
        #expect(rain.first == 0.25 && rain.last == 0.65)
        #expect(Set(rain).count > 2)
    }

    @Test func withoutNowTheWholeDayIsShown() throws {
        let expires = noon.addingTimeInterval(7200)
        func forecast(_ days: [DayForecast]) -> Forecast {
            Forecast(
                place: prague, fetchedAt: noon, current: nil, hours: nil, days: Expiring(days, expires: expires),
                warnings: nil)
        }
        #expect(try #require(forecast([try day(.rain, amount: 8)]).sky(at: noon, in: zone)).fall == .rain)
        // Shown as the row of the day shows it.
        let dry = try #require(forecast([try day(.drizzle, amount: 0)]).sky(at: noon, in: zone))
        #expect(dry.fall == .none && dry.backdrop == .cloud)
        #expect(forecast([try day(.rain, amount: 8)]).sky(at: noon.addingTimeInterval(86_400), in: zone) == nil)
        #expect(forecast([]).sky(at: noon, in: zone) == nil)
    }
}

extension Forecast {
    fileprivate func sky(at date: Date, in zone: TestZone) -> SkyWeather? {
        skyWeather(at: date, timeZone: zone.timeZone, format: WeatherFormat(locale: Locale(identifier: "en_GB")))
    }
}
