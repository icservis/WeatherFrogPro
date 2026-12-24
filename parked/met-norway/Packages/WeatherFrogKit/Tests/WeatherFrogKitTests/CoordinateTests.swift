import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct CoordinateTests {
    @Test(arguments: [
        (91.0, 0.0), (-90.01, 0.0), (0.0, 180.01), (0.0, -181.0),
        (.nan, 0.0), (0.0, .nan), (.infinity, 0.0), (0.0, -.infinity),
    ])
    func rejects(latitude: Double, longitude: Double) {
        #expect(Coordinate(latitude: latitude, longitude: longitude) == nil)
    }

    @Test func acceptsTheLimits() {
        #expect(Coordinate(latitude: 90, longitude: -180) != nil)
        #expect(Coordinate(latitude: -90, longitude: 180) != nil)
    }

    @Test(arguments: [
        (50.0875, "50.09"), (50.1, "50.10"), (7.0, "7.00"), (-0.004, "0.00"),
        (-0.0, "0.00"), (-0.05, "-0.05"), (-33.8688, "-33.87"),
    ])
    func roundsAndFormats(value: Double, expected: String) throws {
        let coordinate = try #require(Coordinate(latitude: value, longitude: value))
        #expect(coordinate.latitudeText == expected)
        #expect(coordinate.longitudeText == expected)
    }

    @Test func nearbyPlacesAreEqualAndNegativeZeroIsNormalised() throws {
        let first = try #require(Coordinate(latitude: -0.001, longitude: 14.4211))
        let second = try #require(Coordinate(latitude: 0, longitude: 14.4189))
        #expect(first == second)
        #expect(first.latitude.sign == .plus)
    }

    /// Sets the C locale to Czech, which makes C formatting use a comma.
    /// `Locale.current` cannot be swapped inside a test process; the formatting uses neither.
    @Test func queryTextKeepsTheDotUnderACommaDecimalLocale() throws {
        let previous = String(cString: try #require(setlocale(LC_NUMERIC, nil)))
        defer { setlocale(LC_NUMERIC, previous) }
        try #require(setlocale(LC_NUMERIC, "cs_CZ.UTF-8") != nil)
        #expect(String(cString: localeconv().pointee.decimal_point) == ",")

        let coordinate = try #require(Coordinate(latitude: 50.09, longitude: -14.42))
        #expect(coordinate.latitudeText == "50.09")
        #expect(coordinate.longitudeText == "-14.42")
    }
}
