import Foundation

/// MET's `sunrise/3.0/sun` answer for one place and day.
public struct SunTimes: Sendable, Hashable {
    public let coordinate: Coordinate
    /// The span of time MET computed.
    public let interval: DateInterval?
    /// `nil` when the sun does not rise that day.
    public let sunrise: Date?
    public let sunriseAzimuth: Double?
    /// `nil` when the sun does not set that day.
    public let sunset: Date?
    public let sunsetAzimuth: Double?
    public let solarNoon: SolarPosition
    public let solarMidnight: SolarPosition

    /// The sun is still up at solar midnight.
    public var isPolarDay: Bool { solarMidnight.isVisible }
    /// The sun is still down at solar noon.
    public var isPolarNight: Bool { !solarNoon.isVisible }

    public init(data: Data) throws {
        self = try JSONDecoder().decode(SunTimes.self, from: data)
    }
}

extension SunTimes: Decodable {
    private enum CodingKeys: String, CodingKey {
        case geometry, when, properties
    }

    private struct When: Decodable {
        let interval: [String]
    }

    private struct Properties: Decodable {
        struct Crossing: Decodable {
            let time: String?
            let azimuth: Double?
        }

        struct Culmination: Decodable {
            let time: String
            let disc_centre_elevation: Double?
            let visible: Bool

            func position() throws -> SolarPosition {
                SolarPosition(
                    time: try METDate.require(time),
                    discCentreElevation: disc_centre_elevation,
                    isVisible: visible)
            }
        }

        let sunrise: Crossing?
        let sunset: Crossing?
        let solarnoon: Culmination
        let solarmidnight: Culmination
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let geometry = try container.decode(PointGeometry.self, forKey: .geometry)
        let when = try container.decodeIfPresent(When.self, forKey: .when)
        let properties = try container.decode(Properties.self, forKey: .properties)

        coordinate = geometry.coordinate
        interval = try when.flatMap { when -> DateInterval? in
            guard when.interval.count == 2 else { return nil }
            let start = try METDate.require(when.interval[0])
            let end = try METDate.require(when.interval[1])
            return start <= end ? DateInterval(start: start, end: end) : nil
        }
        sunrise = try properties.sunrise?.time.map(METDate.require)
        sunriseAzimuth = properties.sunrise?.azimuth
        sunset = try properties.sunset?.time.map(METDate.require)
        sunsetAzimuth = properties.sunset?.azimuth
        solarNoon = try properties.solarnoon.position()
        solarMidnight = try properties.solarmidnight.position()
    }
}
