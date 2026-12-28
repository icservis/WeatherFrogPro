import Foundation

/// A notification to show at a time.
public struct AlertNotice: Sendable, Hashable, Codable, Identifiable {
    /// The same for every notification about one spell, so that a newer one takes the place of the older.
    public let id: String
    public let alert: WeatherAlert
    public let fireAt: Date
    /// The forecast it comes from will have expired by then.
    public let outlivesForecast: Bool
}

/// What has been announced and what is waiting to be. Kept between runs of the app.
/// Of a spell that was announced only times and the level stay, and those until it is over.
public struct AlertRecord: Sendable, Hashable, Codable {
    /// Where alerts are for. The current location has one `id` wherever it is, so the point counts too.
    struct Spot: Sendable, Hashable, Codable {
        /// The weather this near is taken to be the same.
        private static let reach = 50.0

        let place: Place.ID
        let coordinate: Coordinate

        func isSame(as other: Spot) -> Bool {
            place == other.place && coordinate.kilometers(to: other.coordinate) < Self.reach
        }
    }

    struct Pending: Sendable, Hashable, Codable {
        let notice: AlertNotice
        /// The name, the units and the sound it was handed over with.
        let manner: String
    }

    struct Entry: Sendable, Hashable, Codable {
        let id: String
        let spot: Spot
        let family: WeatherAlert.Family
        /// Tells one official warning from another.
        let warning: String?
        var link: URL?
        /// Where the last forecast had the spell. A warning starts when it was last listed.
        var start: Date
        var until: Date
        /// The last forecast had it.
        var isListed = true
        /// The highest level the person knows, from a notification or from the window.
        var told: Int?
        var pending: Pending?
        /// The thunderstorm or ice whose alert stands for this rain.
        var cover: String?
    }

    struct Latest: Sendable, Hashable, Codable {
        let spot: Spot
        let fetchedAt: Date
    }

    var entries: [Entry] = []
    /// The forecast it comes from.
    var latest: Latest?

    public init() {}

    /// The notifications that are waiting.
    public var pending: [AlertNotice] { entries.compactMap(\.pending?.notice) }

    /// Whether the last forecast was one for this place.
    public func isAbout(_ place: Place) -> Bool {
        latest?.spot.isSame(as: Spot(place: place.id, coordinate: place.coordinate)) ?? false
    }

    /// What was due by now has been shown.
    public mutating func settle(at now: Date) {
        for index in entries.indices {
            guard let notice = entries[index].pending?.notice, notice.fireAt <= now else { continue }
            entries[index].told = max(entries[index].told ?? 0, notice.alert.level)
            entries[index].pending = nil
        }
        for index in entries.indices {
            guard let cover = entries[index].cover,
                  let level = entries.first(where: { $0.id == cover })?.told
            else { continue }
            entries[index].told = max(entries[index].told ?? 0, level)
        }
    }

    /// Makes what is waiting news again. For when the notifications themselves were taken back.
    public mutating func forgetPending() {
        for index in entries.indices { entries[index].pending = nil }
        entries.removeAll { $0.told == nil }
    }

    /// The system did not take these. It still has what waited under the same names before.
    public mutating func putBack(_ ids: Set<String>, from old: AlertRecord) {
        for index in entries.indices where ids.contains(entries[index].id) {
            entries[index].pending = old.entries.first { $0.id == entries[index].id }?.pending
        }
        removeUnknown()
    }

    /// Entries that nobody has heard of and that nothing waits for.
    mutating func removeUnknown() {
        entries.removeAll { $0.told == nil && $0.pending == nil && $0.cover == nil }
    }
}

extension Coordinate {
    fileprivate func kilometers(to other: Coordinate) -> Double {
        let radians = Double.pi / 180
        let (from, to) = (latitude * radians, other.latitude * radians)
        let cosine = sin(from) * sin(to) + cos(from) * cos(to) * cos((longitude - other.longitude) * radians)
        // Rounding may carry it past 1, which has no arc.
        return acos(min(1, max(-1, cosine))) * 6371
    }
}
