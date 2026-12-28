import Foundation

/// Where the sun stands, worked out from the time and the place alone. Good to about a quarter of a
/// degree, which is plenty for a drawing. Times of sunrise and sunset that people read come from the
/// forecast, never from here.
public enum SunHeight {
    /// The height at which the upper edge of the sun touches the horizon, with the air bending its light.
    public static let horizon = -0.833

    /// Degrees above the horizon, negative below it.
    public static func degrees(at date: Date, place: Coordinate) -> Double {
        let sun = stand(at: date, place: place)
        let latitude = radians(place.latitude)
        let height = sin(latitude) * sin(sun.declination) + cos(latitude) * cos(sun.declination) * cos(sun.hourAngle)
        return asin(min(1, max(-1, height))) * 180 / .pi
    }

    /// How far it stands to the west: from -1, due east, over 0 in the middle of its way, to 1, due west.
    public static func west(at date: Date, place: Coordinate) -> Double {
        let sun = stand(at: date, place: place)
        let height = radians(degrees(at: date, place: place))
        let west = cos(sun.declination) * sin(sun.hourAngle)
        // Right overhead it stands on no side.
        return cos(height) > 1e-6 ? min(1, max(-1, west / cos(height))) : 0
    }

    /// The angles do not depend on the horizon. `hourAngle` is 0 when the sun is highest, and grows with time.
    private static func stand(at date: Date, place: Coordinate) -> (declination: Double, hourAngle: Double) {
        // Low-precision position of the sun from the Astronomical Almanac, in degrees.
        let days = date.timeIntervalSince(noonOf2000) / 86_400
        let anomaly = radians(357.528 + 0.985_600_3 * days)
        let longitude = radians(280.460 + 0.985_647_4 * days + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly))
        let tilt = radians(23.439 - 0.000_000_4 * days)
        let declination = asin(sin(tilt) * sin(longitude))
        let rightAscension = atan2(cos(tilt) * sin(longitude), cos(longitude))

        let siderealTime = radians(280.460_618_37 + 360.985_647_366_29 * days + place.longitude)
        return (declination, siderealTime - rightAscension)
    }

    /// 1 January 2000, 12:00 UTC.
    private static let noonOf2000 = Date(timeIntervalSince1970: 946_728_000)

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
}
