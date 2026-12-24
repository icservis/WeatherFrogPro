import Foundation

/// Somewhere a person looks at the weather.
public struct Place: Sendable, Hashable, Codable, Identifiable {
    public enum Kind: Sendable, Hashable, Codable {
        case town(Town)
        /// A point marked on the map, with the town it is near.
        case pin(id: UUID, name: String?, near: Town?)
        /// Where the person is now.
        case here(near: Town?)
    }

    /// The `id` of the current location.
    public static let hereID = "here"
    private static let longestName = 60

    public var kind: Kind
    public var coordinate: Coordinate

    public init(kind: Kind, coordinate: Coordinate) {
        self.kind = kind
        self.coordinate = coordinate
    }

    /// `nil` only for a town with coordinates that are not on Earth.
    public init?(town: Town) {
        guard let coordinate = town.coordinate else { return nil }
        self.init(kind: .town(town), coordinate: coordinate)
    }

    public var id: String {
        switch kind {
        case .town(let town): "town-\(town.id)"
        case .pin(let id, _, _): "pin-\(id.uuidString)"
        case .here: Self.hereID
        }
    }

    /// What a person typed as the name of a pin, trimmed and not too long. `nil` when that leaves nothing.
    public static func ownName(_ text: String) -> String? {
        func trimmed(_ text: some StringProtocol) -> String {
            text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let short = trimmed(trimmed(text).prefix(longestName))
        return short.isEmpty ? nil : short
    }

    /// The name of a pin that has none of its own: the town it is near, or else where it is.
    public func unnamedPinName(locale: Locale = .current) -> String {
        guard let town else { return coordinate.text(locale: locale) }
        let name = town.name(in: locale.language)
        return String(localized: "Near \(name)", bundle: #bundle, locale: locale,
                      comment: "Name of a place marked on the map. The value is the nearest town.")
    }

    /// The zone to use before any forecast: the town's, or whole hours from the longitude.
    public var timeZone: TimeZone {
        townTimeZone ?? longitudeTimeZone
    }

    /// The zone to use once the forecast says when a day starts at this place.
    ///
    /// A pin or the current location may be across a border from its nearest town, so the day start
    /// from WeatherKit wins over the town's zone. A town keeps its own zone.
    public func timeZone(startOfDay: Date?) -> TimeZone {
        guard let startOfDay else { return timeZone }
        if case .town = kind { return timeZone }

        if let zone = townTimeZone {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            if calendar.startOfDay(for: startOfDay) == startOfDay { return zone }
        }

        // The instant is local midnight, so the offset is what is missing to a whole day in UTC.
        // To the nearest quarter of an hour, the finest step any zone uses.
        let day = 24 * 3600, quarter = 15 * 60
        let sinceMidnight = Int((startOfDay.timeIntervalSince1970 / Double(quarter)).rounded()) * quarter
        let offset = ((-sinceMidnight % day) + day) % day
        let expected = timeZone.secondsFromGMT(for: startOfDay)
        let closest = [offset - day, offset]
            .filter { (-12 * 3600...14 * 3600).contains($0) }
            .min { abs($0 - expected) < abs($1 - expected) }
        return closest.flatMap { TimeZone(secondsFromGMT: $0) } ?? timeZone
    }

    private var town: Town? {
        switch kind {
        case .town(let town): town
        case .pin(_, _, let near), .here(let near): near
        }
    }

    /// `nil` without a town, or when this system does not know its zone.
    private var townTimeZone: TimeZone? {
        town.flatMap { TimeZone(identifier: $0.timeZoneIdentifier) }
    }

    private var longitudeTimeZone: TimeZone {
        TimeZone(secondsFromGMT: Int((coordinate.longitude / 15).rounded()) * 3600) ?? .gmt
    }
}
