import Foundation
import Testing
@testable import WeatherFrogKit

/// 10 June 2026, 09:30 in Prague.
struct DaySignTests {
    private let zone: TestZone
    private let start: Date
    private let now: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
        now = try zone.at(6, 10, 9, 30)
    }

    private func signed(
        _ condition: WeatherCondition = .drizzle, amount: Double = 0.01, hours: [HourForecast],
        warnings: Int = 0, rain: RainChoice = .millimeters
    ) throws -> DayForecast {
        let expires = now.addingTimeInterval(3600)
        let day = madeDay(
            try zone.at(6, 10), condition: condition, symbol: "cloud.drizzle", chance: 0.51, amount: amount)
        let warning = OfficialWarning(
            agency: "A", summary: "S", region: nil, severity: .minor, detailsURL: URL(filePath: "/"))
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: now, current: nil, hours: Expiring(hours, expires: expires),
            days: Expiring([day], expires: expires),
            warnings: Expiring(
                WarningReport(coverage: .available, warnings: Array(repeating: warning, count: warnings)),
                expires: expires))
        let format = WeatherFormat(choices: UnitChoices(rain: rain), locale: Locale(identifier: "en_GB"))
        return try #require(forecast.signedDays(at: now, timeZone: zone.timeZone, format: format).first)
    }

    /// Three hours of sun and two of cloud today. The one that is over and those of tomorrow do not count.
    private var bright: [HourForecast] {
        madeHours(from: start.addingTimeInterval(-3600), count: 30) { index, date in
            switch index {
            case 1, 2: madeHour(date, condition: .cloudy)
            case 3: madeHour(date, condition: .clear, symbol: "moon.stars", daylight: false)
            case 4, 5: madeHour(date, condition: .clear, symbol: "sun.max")
            default: madeHour(date, condition: .fog, symbol: "cloud.fog")
            }
        }.filter { $0.date < start.addingTimeInterval(5 * 3600) || $0.date >= start.addingTimeInterval(15 * 3600) }
    }

    @Test func aDayWithoutWaterLooksLikeMostOfItsHours() throws {
        let day = try signed(hours: bright)
        #expect(day.condition == .clear && day.symbolName == "sun.max")
        // Only sign and name.
        #expect(day.precipitationChance == 0.51 && day.precipitationAmount == 0.01 && day.high == 12)
    }

    /// Hours of drizzle that is written as zero say their clouds, and the day says the same. Only the running one
    /// keeps its sign, as the headline does.
    @Test(arguments: [WeatherCondition.drizzle, .lightSnow])
    func aDaySaysWhatItsHoursSay(_ condition: WeatherCondition) throws {
        let day = try signed(condition, hours: madeHours(from: start, count: 15) { _, date in
            madeHour(date, condition: condition, symbol: "own", kind: .rain, amount: 0.001)
        })
        #expect(day.condition == .partlyCloudy && day.symbolName == "cloud.sun")
    }

    @Test func withoutHoursItIsMostlyCloudy() throws {
        let day = try signed(hours: [])
        #expect(day.condition == .mostlyCloudy && day.symbolName == "cloud")
    }

    @Test func zeroIsAsWritten() throws {
        #expect(try signed(amount: 0.049, hours: bright).condition == .clear)
        #expect(try signed(amount: 0.05, hours: bright).condition == .drizzle)
        // 0.1 mm is 0.00 in.
        #expect(try signed(amount: 0.1, hours: bright).condition == .drizzle)
        #expect(try signed(amount: 0.1, hours: bright, rain: .inches).condition == .clear)
        #expect(try signed(amount: 0.2, hours: bright, rain: .inches).condition == .drizzle)
    }

    @Test(arguments: WeatherCondition.allCases)
    func stormsHailAndIceStayAsTheyCome(_ condition: WeatherCondition) throws {
        let changes: Set<WeatherCondition> = [.drizzle, .rain, .heavyRain, .lightSnow, .snow, .heavySnow]
        let day = try signed(condition, hours: bright)
        #expect(day.condition == (changes.contains(condition) ? .clear : condition))
    }

    @Test func aWarningKeepsTheSigns() throws {
        #expect(try signed(hours: bright, warnings: 1).condition == .drizzle)
    }
}
