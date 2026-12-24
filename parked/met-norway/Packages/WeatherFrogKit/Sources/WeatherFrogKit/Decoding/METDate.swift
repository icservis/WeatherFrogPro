import Foundation

/// MET's ISO 8601 times, with or without seconds: `2026-12-24T14:00:00Z`, `2026-12-24T07:59+01:00`.
enum METDate {
    static func parse(_ text: String) -> Date? {
        var full = text
        // Without seconds the zone starts right after `yyyy-MM-ddTHH:mm`.
        if let zoneStart = full.index(full.startIndex, offsetBy: 16, limitedBy: full.endIndex),
           zoneStart < full.endIndex, full[zoneStart] != ":" {
            full.insert(contentsOf: ":00", at: zoneStart)
        }
        return try? Date.ISO8601FormatStyle().parse(full)
    }

    static func require(_ text: String) throws -> Date {
        guard let date = parse(text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Unreadable time \(text)"))
        }
        return date
    }

    static func decode<Key: CodingKey>(
        from container: KeyedDecodingContainer<Key>, forKey key: Key
    ) throws -> Date {
        let text = try container.decode(String.self, forKey: key)
        guard let date = parse(text) else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: container, debugDescription: "Unreadable time \(text)")
        }
        return date
    }
}
