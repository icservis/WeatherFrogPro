import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct SunArcTests {
    private static let prague = (50.09, 14.42, "Europe/Prague")
    private static let sydney = (-33.87, 151.21, "Australia/Sydney")
    private static let longyearbyen = (78.22, 15.65, "Arctic/Longyearbyen")

    private func arc(_ place: (Double, Double, String), on date: String, _ daylight: Daylight?) throws -> SunArc {
        let zone = try #require(TimeZone(identifier: place.2))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = try #require(calendar.dateInterval(of: .day, for: Date(date, strategy: .iso8601)))
        let coordinate = try #require(Coordinate(latitude: place.0, longitude: place.1))
        return SunArc(day: day, place: coordinate, daylight: daylight)
    }

    /// The local hours at which the line crosses the ground.
    private func crossings(_ arc: SunArc) -> [Double] {
        let minutes = Int(arc.day.duration / 60)
        let isUp = (0...minutes).map { arc.height(at: CGFloat($0) / CGFloat(minutes)) < arc.horizon }
        return (1...minutes).filter { isUp[$0] != isUp[$0 - 1] }.map { Double($0) / 60 }
    }

    @Test func pragueInJune() throws {
        let arc = try arc(Self.prague, on: "2026-06-12T07:41:00Z", .length(hours: 16, minutes: 18))
        let hours = crossings(arc)
        #expect(arc.kind == .rises)
        try #require(hours.count == 2)
        #expect(abs(hours[0] - 4.88) < 0.1)
        #expect(abs(hours[1] - 21.2) < 0.1)
        #expect(abs(arc.peak - 22) < 0.5)
        #expect(abs(arc.foot - 202) < 0.5)
        // The ground of the drawing lies at 160.
        #expect(abs(arc.horizon - 160) < 3)
    }

    @Test func sydneyInJune() throws {
        let arc = try arc(Self.sydney, on: "2026-06-12T02:00:00Z", .length(hours: 9, minutes: 54))
        let hours = crossings(arc)
        try #require(hours.count == 2)
        #expect(abs(hours[0] - 6.95) < 0.1)
        #expect(abs(hours[1] - 16.88) < 0.1)
        // The sun stands highest around noon there too.
        #expect(arc.height(at: 0.5) < 30)
    }

    @Test func longyearbyenWithoutSunset() throws {
        let arc = try arc(Self.longyearbyen, on: "2026-06-21T12:00:00Z", .polarDay)
        #expect(arc.kind == .staysUp)
        #expect(crossings(arc).isEmpty)
        #expect(arc.foot <= arc.horizon)
    }

    @Test func longyearbyenWithoutSunrise() throws {
        let arc = try arc(Self.longyearbyen, on: "2026-12-25T12:00:00Z", .polarNight)
        #expect(arc.kind == .staysDown)
        #expect(crossings(arc).isEmpty)
        // Room for the words over the ground.
        #expect(arc.horizon >= 53)
        #expect(arc.peak > arc.horizon)
    }

    /// All times missing reads as polar night, which Prague does not have.
    @Test(arguments: [Daylight.polarNight, .polarDay, nil])
    func missingTimesAreNoPolarNight(daylight: Daylight?) throws {
        let arc = try arc(Self.prague, on: "2026-06-12T07:41:00Z", daylight)
        #expect(arc.kind == .rises)
        #expect(crossings(arc).count == 2)
    }

    @Test(arguments: ["2026-03-29T10:00:00Z", "2026-10-25T10:00:00Z"])
    func daysOf23And25HoursFillTheWidth(date: String) throws {
        let arc = try arc(Self.prague, on: date, nil)
        #expect(arc.day.duration != 24 * 3600)
        let line = arc.line(width: 402).boundingRect
        #expect(abs(line.minX) < 0.01)
        #expect(abs(line.maxX - 402) < 0.01)
        #expect(arc.share(of: arc.day.end) == 1)
    }

    /// The sun hardly moves up or down there.
    @Test func isFlatAtThePole() throws {
        let arc = try arc((90, 0, "UTC"), on: "2026-06-21T12:00:00Z", .polarDay)
        #expect(arc.kind == .staysUp)
        #expect(arc.foot - arc.peak < 10)
    }
}
