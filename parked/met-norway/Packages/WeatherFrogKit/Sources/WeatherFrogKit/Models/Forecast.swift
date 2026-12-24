import Foundation

/// MET's `locationforecast/2.0/complete` answer.
public struct Forecast: Sendable, Hashable {
    public let updatedAt: Date
    public let coordinate: Coordinate
    /// Metres above sea level.
    public let altitude: Double?
    /// Unit of each value as MET names it, for example `"wind_speed": "m/s"`.
    public let units: [String: String]
    public let steps: [ForecastStep]

    public init(data: Data) throws {
        self = try JSONDecoder().decode(Forecast.self, from: data)
    }
}

extension Forecast: Decodable {
    private enum CodingKeys: String, CodingKey {
        case geometry, properties
    }

    private struct Properties: Decodable {
        struct Meta: Decodable {
            let updated_at: String
            let units: [String: String]?
        }

        let meta: Meta
        let timeseries: [ForecastStep]
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let geometry = try container.decode(PointGeometry.self, forKey: .geometry)
        let properties = try container.decode(Properties.self, forKey: .properties)
        guard let updatedAt = METDate.parse(properties.meta.updated_at) else {
            throw DecodingError.dataCorruptedError(
                forKey: .properties, in: container, debugDescription: "Unreadable updated_at")
        }
        self.updatedAt = updatedAt
        self.coordinate = geometry.coordinate
        self.altitude = geometry.altitude
        self.units = properties.meta.units ?? [:]
        self.steps = properties.timeseries
    }
}
