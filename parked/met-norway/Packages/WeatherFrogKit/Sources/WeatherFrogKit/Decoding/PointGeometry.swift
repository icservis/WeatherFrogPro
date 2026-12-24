/// GeoJSON point: `[longitude, latitude]` or `[longitude, latitude, altitude]`.
struct PointGeometry: Decodable {
    let coordinate: Coordinate
    let altitude: Double?

    private enum CodingKeys: String, CodingKey {
        case coordinates
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let values = try container.decode([Double].self, forKey: .coordinates)
        guard values.count >= 2,
              let coordinate = Coordinate(latitude: values[1], longitude: values[0])
        else {
            throw DecodingError.dataCorruptedError(
                forKey: .coordinates, in: container, debugDescription: "Not a point")
        }
        self.coordinate = coordinate
        altitude = values.count > 2 ? values[2] : nil
    }
}
