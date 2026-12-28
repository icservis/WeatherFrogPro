import Foundation
import Testing
@testable import WeatherFrogKit

/// 10 June 2026, 09:30 in Prague.
struct HourSignTests {
    private let zone: TestZone
    private let now: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        now = try zone.at(6, 10, 9, 30)
    }

    /// The running hour and the next one, both with this weather.
    private func signed(
        _ condition: WeatherCondition = .drizzle, amount: Double = 0.01, daylight: Bool = true, warnings: Int = 0,
        rain: RainChoice = .millimeters
    ) throws -> [HourForecast] {
        let hours = madeHours(from: try zone.at(6, 10, 9), count: 2) { _, date in
            madeHour(date, condition: condition, symbol: "own", daylight: daylight, kind: .rain, amount: amount)
        }
        let expires = now.addingTimeInterval(3600)
        let warning = OfficialWarning(
            agency: "A", summary: "S", region: nil, severity: .minor, detailsURL: URL(filePath: "/"))
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: now, current: nil, hours: Expiring(hours, expires: expires),
            days: nil,
            warnings: Expiring(
                WarningReport(coverage: .available, warnings: Array(repeating: warning, count: warnings)),
                expires: expires))
        return forecast.signedHours(
            at: now, format: WeatherFormat(choices: UnitChoices(rain: rain), locale: Locale(identifier: "en_GB")))
    }

    @Test func anHourWithoutWaterLooksLikeItsClouds() throws {
        let hours = try signed()
        // The running one says what the headline says.
        #expect(hours[0].condition == .drizzle && hours[0].symbolName == "own")
        #expect(hours[1].condition == .partlyCloudy && hours[1].symbolName == "cloud.sun")
        #expect(hours[1].precipitationAmount == 0.01 && hours[1].temperature == hours[0].temperature)
        #expect(try signed(daylight: false)[1].symbolName == "cloud.moon")
    }

    @Test func zeroIsAsWritten() throws {
        #expect(try signed(amount: 0.049)[1].condition == .partlyCloudy)
        #expect(try signed(amount: 0.05)[1].condition == .drizzle)
        // 0.1 mm is 0.00 in.
        #expect(try signed(amount: 0.1)[1].condition == .drizzle)
        #expect(try signed(amount: 0.1, rain: .inches)[1].condition == .partlyCloudy)
        #expect(try signed(amount: .nan)[1].condition == .drizzle)
    }

    @Test(arguments: WeatherCondition.allCases)
    func stormsHailAndIceStayAsTheyCome(_ condition: WeatherCondition) throws {
        let changes: Set<WeatherCondition> = [.drizzle, .rain, .heavyRain, .lightSnow, .snow, .heavySnow]
        #expect(try signed(condition)[1].condition == (changes.contains(condition) ? .partlyCloudy : condition))
    }

    @Test func aWarningKeepsTheSigns() throws {
        #expect(try signed(warnings: 1)[1].condition == .drizzle)
    }

    /// The words say "Dry until Sunday" and no cloud with rain stands before it.
    @Test func whatIsCalledDryHasNoSignOfRain() throws {
        let mood = SampleMood.faintDrizzle
        let forecast = Forecast.sample(
            mood, at: try Places.prague(), date: mood.moment, timeZone: zone.timeZone, lifetime: 24 * 3600)
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        let weather = try #require(WidgetWeather(
            forecast: forecast, now: mood.moment, timeZone: zone.timeZone, format: format))
        #expect(weather.sentences.first == "Dry until Sunday.")
        let raw = try #require(forecast.hours).value
        #expect(raw.prefix(24).contains { $0.condition == .drizzle })
        #expect(!weather.hours.columns.contains { $0.symbolName.contains("rain") || $0.symbolName.contains("drizzle") })
        for hour in forecast.signedHours(at: mood.moment, format: format) where hour.condition.mayBeNothing {
            #expect(format.showsRain(hour.precipitationAmount), "\(hour.date)")
        }
    }
}
