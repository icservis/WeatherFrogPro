import Foundation
import Testing
import WeatherFrogKit

struct HourSentenceTests {
    private func sentence(_ condition: WeatherCondition, chance: Double = 0, amount: Double = 0) throws -> String {
        let hour = HourForecast(
            date: Date(timeIntervalSince1970: 0), condition: condition, symbolName: "cloud", isDaylight: true,
            temperature: 5, feelsLike: 5, dewPoint: 2, precipitation: .none, precipitationChance: chance,
            precipitationAmount: amount, snowfall: 0, humidity: 0.8, pressure: 1000, cloudCover: 1,
            visibility: 9000, uvIndex: 0, wind: Wind(speed: 3, gust: nil, direction: 90))
        return HourSentence.text(
            hour, isNow: true, isFirstOfDay: true, timeZone: try #require(TimeZone(identifier: "Europe/Prague")),
            format: WeatherFormat(locale: Locale(identifier: "en_GB")))
    }

    @Test(arguments: WeatherCondition.allCases)
    func rainAndSnowAreNeverDry(_ condition: WeatherCondition) throws {
        let parts = try sentence(condition, amount: 0.04).components(separatedBy: ", ")
        #expect(parts.contains("dry") == (Falling(condition) == .none))
        #expect(parts.count == (Falling(condition) == .none ? 5 : 4))
    }

    @Test func aChanceIsStillSaid() throws {
        #expect(try sentence(.rain, chance: 0.4).contains(", chance of precipitation 40%, wind"))
    }
}
