import Foundation
import Testing
@testable import WeatherFrogKit

struct RoadTripTests {
    private let zone: TestZone

    init() throws { zone = try TestZone("Europe/Prague") }

    @Test func arrival() throws {
        var trip = try madeTrip(stops: 5, hours: 4, leaving: try zone.at(6, 10, 8), zones: [zone.timeZone])
        #expect(trip.arrival(at: 0) == (try zone.at(6, 10, 8)))
        #expect(trip.arrival(at: 0.25) == (try zone.at(6, 10, 9)))
        #expect(trip.arrival(at: 1) == (try zone.at(6, 10, 12)))
        trip.leaving = try zone.at(6, 11, 20)
        #expect(trip.arrival(at: 1) == (try zone.at(6, 12, 0)))
    }

    @Test func aStopSpeaksForTheRoadHalfwayToTheNext() throws {
        let trip = try madeTrip(stops: 5, hours: 4, leaving: try zone.at(6, 10, 8), zones: [zone.timeZone])
        #expect(trip.stops.map(trip.stretch) == [0...0.125, 0.125...0.375, 0.375...0.625, 0.625...0.875, 0.875...1])
    }

    @Test func theHourThatHoldsTheMoment() throws {
        let start = try zone.at(6, 10, 0)
        // The temperature is the hour of the day.
        let hours = madeHours(from: start, count: 48) { madeHour($1, temperature: Double($0)) }
        let forecast = try alertForecast(hours, at: start)
        let all = Dictionary(uniqueKeysWithValues: (0..<3).map { ($0, forecast) })
        var trip = try madeTrip(stops: 3, hours: 2, leaving: try zone.at(6, 10, 8, 59), zones: [zone.timeZone])
        var readings = trip.readings(all, at: start)
        #expect(readings.map(\.hour.temperature) == [8, 9, 10])
        #expect(readings.map(\.id) == [0, 1, 2])
        #expect(readings[1].hour == hours[9])
        #expect(readings[1].date == (try zone.at(6, 10, 9, 59)))
        // On the hour the next one begins.
        trip.leaving = try zone.at(6, 10, 9)
        readings = trip.readings(all, at: start)
        #expect(readings.map(\.hour.temperature) == [9, 10, 11])
        // Over midnight into the next day.
        trip.leaving = try zone.at(6, 10, 22, 30)
        #expect(trip.readings(all, at: start).map(\.hour.temperature) == [22, 23, 24])
    }

    @Test func noReadingWithoutHours() throws {
        let start = try zone.at(6, 10, 8)
        let trip = try madeTrip(stops: 4, hours: 3, leaving: start, zones: [zone.timeZone])
        var forecasts = try roadForecasts([.dry, .dry, .dry, .dry], from: start)
        // Its last hour ends at 10:00, when one is there.
        forecasts[2] = try alertForecast(madeHours(from: start, count: 2), at: start)
        forecasts[1] = nil
        forecasts[3] = try alertForecast(madeHours(from: start, count: 24), at: start, lifetime: 600)
        #expect(trip.readings(forecasts, at: start).map(\.id) == [0, 3])
        #expect(trip.readings(forecasts, at: start.addingTimeInterval(600)).map(\.id) == [0])
        forecasts[0] = try alertForecast(nil, at: start)
        #expect(trip.readings(forecasts, at: start).map(\.id) == [3])
    }

    @Test func theLatestLeaving() throws {
        let start = try zone.at(6, 10, 0)
        var trip = try madeTrip(stops: 3, hours: 4, leaving: start, zones: [zone.timeZone])
        #expect(trip.latestLeaving([:], at: start) == nil)
        var forecasts = try roadForecasts([.dry, .dry, .dry], from: start, count: 24)
        let latest = try #require(trip.latestLeaving(forecasts, at: start))
        #expect(latest == (try zone.at(6, 10, 19)))
        trip.leaving = latest
        #expect(trip.readings(forecasts, at: start).count == 3)
        // The middle has hours until noon only.
        forecasts[1] = try alertForecast(madeHours(from: start, count: 12), at: start)
        #expect(trip.latestLeaving(forecasts, at: start) == (try zone.at(6, 10, 9)))
        forecasts[1] = nil
        #expect(trip.latestLeaving(forecasts, at: start) == latest)
    }

    @Test func theTimeAtAStop() throws {
        let london = try TestZone("Europe/London")
        let trip = try madeTrip(
            stops: 2, hours: 2.05, leaving: try zone.at(6, 10, 8, 4), zones: [zone.timeZone, london.timeZone])
        #expect(trip.time(at: trip.stops[0], format("cs_CZ")) == "8:05")
        // 10:07 in Prague.
        #expect(trip.time(at: trip.stops[1], format("en_GB")) == "09:05")
        #expect(trip.time(at: trip.stops[1], format("en_US")) == "9:05\u{202F}AM")
    }

    /// A place never gets the severity or the link of another one.
    @Test func eachWarningOnce() throws {
        let start = try zone.at(6, 10, 8)
        let trip = try madeTrip(stops: 4, hours: 3, leaving: start, zones: [zone.timeZone])
        let ice = madeWarning("Ledovka"), icier = madeWarning("Ledovka", severity: .extreme, link: "b")
        let elsewhere = madeWarning("Ledovka", region: "Brno")
        let forecasts = [
            0: try alertForecast([], warnings: [ice, ice], at: start),
            // The same twice for one place: the worse one counts.
            1: try alertForecast([], warnings: [ice, icier], at: start),
            2: try alertForecast([], warnings: [elsewhere, icier], at: start),
            3: try alertForecast([], warnings: [madeWarning("Vítr")], at: start, lifetime: 60),
        ]
        let warnings = trip.warnings(forecasts, at: start)
        #expect(warnings.map(\.warning) == [ice, icier, elsewhere, madeWarning("Vítr")])
        #expect(warnings.map(\.stops) == [[0], [1, 2], [2], [3]])
        #expect(trip.warnings(forecasts, at: start.addingTimeInterval(60)).count == 3)
        #expect(trip.warnings([:], at: start).isEmpty)
    }
}

struct RoadHazardTests {
    private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test(arguments: RoadHazard.allCases)
    func eachKind(hazard: RoadHazard) {
        #expect(RoadHazard(hour(hazard, date)) == hazard)
    }

    /// The bar of the outlook, 30 % and 0.1 mm.
    @Test func theNumbersAreEnough() {
        #expect(RoadHazard(alertHour(date, kind: .rain, chance: 0.3, amount: 0.1)) == .rain)
        #expect(RoadHazard(alertHour(date, kind: .rain, chance: 0.29, amount: 5)) == .dry)
        #expect(RoadHazard(alertHour(date, kind: .rain, chance: 1, amount: 0.09)) == .dry)
        #expect(RoadHazard(alertHour(date, kind: .snow, chance: 0.5, amount: 1, snowfall: 5)) == .snow)
        #expect(RoadHazard(alertHour(date, kind: .mixed, chance: 0.5, amount: 1, snowfall: 5)) == .snow)
        #expect(RoadHazard(alertHour(date, kind: .mixed, chance: 0.5, amount: 1)) == .rain)
        #expect(RoadHazard(alertHour(date, condition: .fog, kind: .rain, chance: 0.5, amount: 1)) == .rain)
    }

    /// As for the alerts, unless the word is snow.
    @Test func sleetIsSnowOnlyWhenSomeOfItStays() {
        #expect(RoadHazard(alertHour(date, condition: .sleet, kind: .sleet, chance: 0.8, amount: 2)) == .rain)
        #expect(RoadHazard(
            alertHour(date, condition: .sleet, kind: .sleet, chance: 0.8, amount: 2, snowfall: 5)) == .snow)
        #expect(RoadHazard(alertHour(date, condition: .lightSnow, kind: .sleet, chance: 0.8, amount: 2)) == .snow)
    }

    /// A sign of rain, of snow or of a storm never stands on a road that is called dry.
    @Test(arguments: WeatherCondition.allCases)
    func theWordIsEnough(condition: WeatherCondition) {
        let little = RoadHazard(alertHour(date, condition: condition, chance: 0.1, amount: 0.05))
        #expect((little >= .rain) == (Falling(condition) != .none))
        let nothing = RoadHazard(alertHour(date, condition: condition, chance: 0.1, amount: 0.04))
        #expect((nothing >= .rain) == (Falling(condition) != .none && !condition.mayBeNothing))
        #expect((nothing == .fog) == (condition == .fog))
    }

    /// The service calls it rain, but the amount is written as zero.
    @Test func noSignOfRainBesideADryRoad() throws {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let trip = try madeTrip(stops: 2, hours: 1, leaving: start, zones: [.gmt])
        for (amount, hazard, condition) in [(0.04, RoadHazard.dry, WeatherCondition.cloudy), (0.05, .rain, .drizzle)] {
            let forecast = try alertForecast(madeHours(from: start, count: 3) {
                alertHour($1, condition: .drizzle, kind: .rain, chance: 0.2, amount: amount)
            }, at: start)
            let reading = try #require(trip.readings([0: forecast], at: start).first)
            #expect(reading.hazard == hazard)
            #expect(Falling(reading.signedHour.condition) == Falling(condition))
            #expect(reading.hour.condition == .drizzle)
            #expect(reading.signedHour.temperature == reading.hour.temperature)
        }
    }

    @Test func theSkyIsThatOfTheHour() throws {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let trip = try madeTrip(stops: 2, hours: 1, leaving: start, zones: [.gmt])
        let reading = try #require(trip.readings(try roadForecasts([.snow, .dry], from: start), at: start).first)
        #expect(reading.skyWeather(format("en_GB")).fall == .snow)
    }
}
