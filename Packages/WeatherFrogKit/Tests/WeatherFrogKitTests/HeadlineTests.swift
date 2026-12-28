import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct HeadlineTests {
    private let zone: TestZone
    private let observed: Date
    private let expiry: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        observed = try zone.at(6, 10, 9, 50)
        expiry = try zone.at(6, 10, 10, 5)
    }

    private func made(current: Bool = true, hours: Bool = true) throws -> Forecast {
        let now = CurrentWeather(
            date: observed, condition: .rain, symbolName: "cloud.rain", isDaylight: false, temperature: 4,
            feelsLike: 1, dewPoint: 2, humidity: 0.9, pressure: 999, cloudCover: 1, visibility: 500,
            uvIndex: 0, wind: Wind(speed: 8, gust: 12, direction: 200))
        let list = madeHours(from: try zone.at(6, 10, 9), count: 3) {
            madeHour($1, temperature: Double(20 + $0))
        }
        return Forecast(
            place: try Places.prague(), fetchedAt: observed,
            current: current ? Expiring(now, expires: expiry) : nil,
            hours: hours ? Expiring(list, expires: try zone.at(6, 10, 11, 30)) : nil,
            days: nil, warnings: nil)
    }

    @Test func currentWeatherWhileItLasts() throws {
        let headline = try #require(try made().headline(at: expiry.addingTimeInterval(-1)))
        #expect(headline.source == .current(observed))
        #expect(headline.condition == .rain)
        #expect(headline.symbolName == "cloud.rain")
        #expect(!headline.isDaylight)
        #expect(headline.temperature == 4)
        #expect(headline.feelsLike == 1)
        #expect(headline.dewPoint == 2)
        #expect(headline.visibility == 500)
        #expect(headline.humidity == 0.9)
        #expect(headline.pressure == 999)
        #expect(headline.uvIndex == 0)
        #expect(headline.wind == Wind(speed: 8, gust: 12, direction: 200))
    }

    @Test func theRunningHourFromTheExpiryInstant() throws {
        let headline = try #require(try made().headline(at: expiry))
        #expect(headline.source == .hour(try zone.at(6, 10, 10)))
        #expect(headline.temperature == 21)
        #expect(headline.feelsLike == 19)
        #expect(headline.dewPoint == 16)
        #expect(headline.visibility == 10_000)
        #expect(headline.pressure == 1012)
    }

    @Test func theRunningHourIsMeasuredWhileThatLasts() throws {
        let forecast = try made()
        let now = expiry.addingTimeInterval(-1)
        let plain = try #require(forecast.hours?.value)
        let hours = forecast.measuredHours(at: now)
        #expect(hours[0] == plain[0] && hours[2] == plain[2])
        #expect(hours[1].date == plain[1].date)
        #expect(hours[1].temperature == 4 && hours[1].condition == .rain && hours[1].symbolName == "cloud.rain")
        #expect(hours[1].wind == Wind(speed: 8, gust: 12, direction: 200))
        #expect(hours[1].precipitationAmount == plain[1].precipitationAmount)
        #expect(forecast.measuredHours(at: expiry) == plain)
        #expect(try made(current: false).measuredHours(at: now) == plain)
        #expect(try made(hours: false).measuredHours(at: now).isEmpty)
    }

    /// 14° measured on a day with a high of 12° and a low of 5° would else stand beside "↑12°".
    @Test(arguments: [(14.0, 14.0, 5.0), (11, 12, 5), (3, 12, 3), (.nan, 12, 5)])
    func whatIsMeasuredLiesWithinToday(measured: Double, high: Double, low: Double) throws {
        let days = [try zone.at(6, 10), try zone.at(6, 11)].map { madeDay($0) }
        let current = CurrentWeather(
            date: observed, condition: .clear, symbolName: "sun.max", isDaylight: true, temperature: measured,
            feelsLike: 1, dewPoint: 2, humidity: 0.9, pressure: 999, cloudCover: 0, visibility: 500, uvIndex: 0,
            wind: Wind(speed: 8, gust: 12, direction: 200))
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: observed, current: Expiring(current, expires: expiry),
            hours: try made().hours, days: Expiring(days, expires: .distantFuture), warnings: nil)
        let held = try #require(forecast.holdingHeadline(at: observed, timeZone: zone.timeZone).days?.value)
        #expect(held.map(\.high) == [high, 12] && held.map(\.low) == [low, 5])
        let widget = try #require(WidgetWeather(
            forecast: forecast, now: observed, timeZone: zone.timeZone, format: format("en_GB")))
        #expect(widget.high == "\(Int(high))°" && widget.low == "\(Int(low))°")
    }

    @Test func nothingWithoutUsableData() throws {
        // Expired hours, a time after the last hour, a time before the first, and no parts at all.
        #expect(try made().headline(at: try zone.at(6, 10, 11, 30)) == nil)
        #expect(try made(current: false).headline(at: try zone.at(6, 10, 8, 59)) == nil)
        #expect(try made(hours: false).headline(at: expiry) == nil)
        #expect(try made(current: false, hours: false).headline(at: observed) == nil)
    }
}
