import Foundation
import Testing
import WeatherFrogKit

struct SpokenChartTests {
    /// Who listens is told of the rain that others see, and of no other.
    @Test(arguments: [("en_GB", 0.04, false), ("en_GB", 0.06, true), ("en_US", 0.1, false), ("en_US", 0.3, true)])
    func onlyRainThatIsShownIsTold(locale: String, amount: Double, isTold: Bool) throws {
        let start = try Date("2026-06-12T08:00:00Z", strategy: .iso8601)
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let hours = (0..<72).map { index in
            HourForecast(
                date: start.addingTimeInterval(Double(index) * 3600), condition: .cloudy, symbolName: "cloud",
                isDaylight: true, temperature: 10, feelsLike: 10, dewPoint: 2,
                precipitation: index == 2 ? .rain : .none, precipitationChance: 0.5,
                precipitationAmount: index == 2 ? amount : 0, snowfall: 0, humidity: 0.8, pressure: 1000,
                cloudCover: 1, visibility: 9000, uvIndex: 0, wind: Wind(speed: 3, gust: nil, direction: 90))
        }
        let chart = try #require(Meteogram(hours: hours, days: [], timeZone: zone, now: start))
        let text = MeteogramSummary.text(
            chart, timeZone: zone, format: WeatherFormat(locale: Locale(identifier: locale)))
        #expect(text.contains("first rain") == isTold)
        #expect(text.contains("no rain or snow") == !isTold)
    }
}
