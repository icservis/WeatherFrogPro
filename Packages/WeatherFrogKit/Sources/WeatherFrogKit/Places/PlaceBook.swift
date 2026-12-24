import Foundation

/// The places a person keeps and has looked at lately.
/// The current location is in neither list: it has its own row in the app, and is held apart here.
public struct PlaceBook: Sendable, Hashable, Codable {
    public struct Recent: Sendable, Hashable, Codable {
        public let place: Place
        public let lastUsed: Date

        public init(place: Place, lastUsed: Date) {
            self.place = place
            self.lastUsed = lastUsed
        }
    }

    /// The current location as it was last found.
    public struct Here: Sendable, Hashable, Codable {
        public let place: Place
        public let found: Date
    }

    /// How old the current location may be before it is asked for again.
    private static let hereLifetime: TimeInterval = 15 * 60

    /// A recent place is kept this long after it was last used.
    private static let recentLifetime: TimeInterval = 48 * 60 * 60

    /// In the order the person chose.
    public private(set) var pinned: [Place] = []
    /// Newest first.
    public private(set) var recent: [Recent] = []
    public private(set) var here: Here?

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // Added one by one, so a file cannot bring in what the rules do not allow.
        for place in try values.decode([Place].self, forKey: .pinned) {
            pin(place)
        }
        for entry in try values.decode([Recent].self, forKey: .recent).sorted(by: { $0.lastUsed < $1.lastUsed }) {
            use(entry.place, at: entry.lastUsed)
        }
        if let found = try values.decodeIfPresent(Here.self, forKey: .here) {
            locate(found.place, at: found.found)
        }
    }

    /// Adds what another book holds on top of this one. For changes made while the file could not be read.
    public mutating func add(_ other: PlaceBook) {
        for place in other.pinned {
            pin(place)
        }
        for entry in other.recent.reversed() {
            use(entry.place, at: entry.lastUsed)
        }
        if let found = other.here, here.map({ $0.found < found.found }) ?? true {
            here = found
        }
    }

    /// Takes a new current location. Anything else is ignored.
    public mutating func locate(_ place: Place, at date: Date) {
        guard isHere(place) else { return }
        here = Here(place: place, found: date)
    }

    public mutating func forgetHere() {
        here = nil
    }

    /// There is no current location, or it is too old to go by.
    public func isHereOld(at date: Date) -> Bool {
        guard let here else { return true }
        // A date in the future, left by a wrong clock, counts as old too.
        return !(0..<Self.hereLifetime).contains(date.timeIntervalSince(here.found))
    }

    public func place(withID id: Place.ID) -> Place? {
        if id == Place.hereID { return here?.place }
        return pinned.first { $0.id == id } ?? recent.first { $0.place.id == id }?.place
    }

    /// Records that a place was looked at. A pinned one stays where it is.
    public mutating func use(_ place: Place, at date: Date) {
        guard !isHere(place), !isPinned(place) else { return }
        recent.removeAll { $0.place.id == place.id }
        let index = recent.firstIndex { $0.lastUsed <= date } ?? recent.endIndex
        recent.insert(Recent(place: place, lastUsed: date), at: index)
    }

    /// Adds a place to the end of the pinned ones.
    public mutating func pin(_ place: Place) {
        guard !isHere(place), !isPinned(place) else { return }
        recent.removeAll { $0.place.id == place.id }
        pinned.append(place)
    }

    /// The place becomes a recent one, so it does not disappear at once.
    public mutating func unpin(_ place: Place, at date: Date) {
        guard let index = pinned.firstIndex(where: { $0.id == place.id }) else { return }
        use(pinned.remove(at: index), at: date)
    }

    public mutating func remove(_ place: Place) {
        pinned.removeAll { $0.id == place.id }
        recent.removeAll { $0.place.id == place.id }
    }

    /// Works like SwiftUI's `move(fromOffsets:toOffset:)`: the destination counts places before the move.
    public mutating func movePinned(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        let valid = offsets.filteredIndexSet { pinned.indices.contains($0) }
        let target = min(max(destination, 0), pinned.count)
        let moved = valid.map { pinned[$0] }
        for index in valid.reversed() {
            pinned.remove(at: index)
        }
        pinned.insert(contentsOf: moved, at: target - valid.count(in: 0..<target))
    }

    /// Names a pin. An empty name takes the name away.
    public mutating func rename(pin id: UUID, to name: String) {
        let own = Place.ownName(name)
        func renamed(_ place: Place) -> Place {
            guard case .pin(id, _, let near) = place.kind else { return place }
            return Place(kind: .pin(id: id, name: own, near: near), coordinate: place.coordinate)
        }
        pinned = pinned.map(renamed)
        recent = recent.map { Recent(place: renamed($0.place), lastUsed: $0.lastUsed) }
    }

    /// Drops recent places that have not been used for 48 hours.
    public mutating func forgetOld(at date: Date) {
        // A date in the future, left by a wrong clock, would otherwise keep a place for ever.
        recent = recent
            .map { Recent(place: $0.place, lastUsed: min($0.lastUsed, date)) }
            .filter { date.timeIntervalSince($0.lastUsed) < Self.recentLifetime }
    }

    private func isHere(_ place: Place) -> Bool {
        if case .here = place.kind { true } else { false }
    }

    private func isPinned(_ place: Place) -> Bool {
        pinned.contains { $0.id == place.id }
    }
}
