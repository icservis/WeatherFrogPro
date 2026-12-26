import Foundation
import Testing
import WeatherFrogKit

struct SunLabelsTests {
    private let zone = TimeZone(identifier: "Europe/Prague")!
    private let nothing = SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: nil, dusk: nil)

    private func labels(_ sun: SunTimes, latitude: Double, longitude: Double, on date: String) throws -> SunLabels {
        let day = LocalDay(try Date(date, strategy: .iso8601), timeZone: zone)
        let place = try #require(Coordinate(latitude: latitude, longitude: longitude))
        let arc = SunArc(day: day.interval, place: place, daylight: Daylight(sun))
        return SunLabels(sun, kind: arc.kind, timeZone: zone, locale: Locale(identifier: "en_GB"))
    }

    @Test func missingTimesSayNothingInPrague() throws {
        let labels = try labels(nothing, latitude: 50.09, longitude: 14.42, on: "2026-12-25T10:00:00Z")
        #expect(labels.wholeDay == nil)
        #expect(labels.sunrise == nil && labels.sunset == nil && labels.length == nil)
    }

    @Test func thePolarNightIsNamed() throws {
        let labels = try labels(nothing, latitude: 78.22, longitude: 15.65, on: "2026-12-25T10:00:00Z")
        #expect(labels.wholeDay == "The sun does not rise")
    }
}
