import Foundation
import Testing
@testable import WeatherFrogKit

/// Checked against facts that need no other program: the tilt of the Earth and the latitude.
@Suite struct SunHeightTests {
    private static let tilt = 23.44

    /// The heights of one day, minute by minute, from midnight UTC.
    private func heights(_ year: Int, _ month: Int, _ day: Int, at place: Coordinate) throws -> [(Date, Double)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let start = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
        return (0..<1440).map { minute in
            let date = start.addingTimeInterval(Double(minute) * 60)
            return (date, SunHeight.degrees(at: date, place: place))
        }
    }

    @Test func noonAtTheSolstices() throws {
        let prague = try Places.prague()
        let summer = try #require(try heights(2026, 6, 21, at: prague).map(\.1).max())
        let winter = try #require(try heights(2026, 12, 21, at: prague).map(\.1).max())
        #expect(abs(summer - (90 - prague.latitude + Self.tilt)) < 0.1)
        #expect(abs(winter - (90 - prague.latitude - Self.tilt)) < 0.1)
    }

    @Test func southOfTheEquatorTheSeasonsAreTurnedRound() throws {
        let sydney = try Places.sydney()
        let june = try #require(try heights(2026, 6, 21, at: sydney).map(\.1).max())
        #expect(abs(june - (90 + sydney.latitude - Self.tilt)) < 0.1)
    }

    @Test func midnightSunAndPolarNight() throws {
        let svalbard = try #require(Coordinate(latitude: 78.2233, longitude: 15.6469))
        let june = try #require(try heights(2026, 6, 21, at: svalbard).map(\.1).min())
        let december = try #require(try heights(2026, 12, 21, at: svalbard).map(\.1).max())
        #expect(abs(june - (svalbard.latitude + Self.tilt - 90)) < 0.1)
        #expect(december < -10)
    }

    /// At an equinox the sun is up for about twelve hours and stands highest close to noon by the sun.
    @Test func equinoxOnTheMeridian() throws {
        let day = try heights(2026, 3, 20, at: try #require(Coordinate(latitude: 0, longitude: 0)))
        let up = day.filter { $0.1 > SunHeight.horizon }.count
        #expect(abs(up - 12 * 60) < 10)
        let highest = try #require(day.max { $0.1 < $1.1 })
        // The equation of time is about seven and a half minutes in March.
        let noon = try #require(day.first).0.addingTimeInterval((12 * 60 + 7.5) * 60)
        #expect(abs(highest.0.timeIntervalSince(noon)) < 2 * 60)
    }
}
