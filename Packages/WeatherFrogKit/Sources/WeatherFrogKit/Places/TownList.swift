import Foundation
import SQLite3

public enum TownListError: Error, Equatable, Sendable {
    /// The list is not in the app.
    case missing
    case cannotOpen(code: Int32)
    case failed(code: Int32)
}

/// The towns that come with the app, searched without a network.
public actor TownList {
    /// How far a town is taken to reach from its centre, in km per square root of thousands of people:
    /// 0.35 km for 1,000 people, 12 km for a million.
    private static let cityRadius = 0.35
    private static let earthRadius = 6371.0
    /// In km. A town on the road counts as much as one twice as large that lies so far beside it.
    private static let nearness = 4.0
    private static let exactMatchWeight = 40
    private static let ownNameWeight = 20
    /// In km, added to the way from the start to a town. Without it the villages next to the start would come before
    /// every city.
    private static let startNearness = 100.0
    /// With a start, a part of a city counts so many times less, as its weather is that of the city. So does whatever
    /// lies within `ownCity` km of the start: the districts there, many of which the list has as towns, would else fill
    /// the first places, and so short a drive needs no weather.
    private static let partOfCityShare = 5.0
    private static let ownCity = 15.0
    /// So many towns are read at once in a search. Nearly always the first page is enough.
    private static let pageSize = 100

    private static let columns = """
        SELECT t.id, t.name, t.name_cs, r.name, r.name_cs, t.country, t.lat, t.lon, z.name, t.population, t.kind
        FROM towns t LEFT JOIN regions r ON r.id = t.region JOIN zones z ON z.id = t.zone
        """

    private let database: Database

    public init() throws(TownListError) {
        guard let url = Bundle.module.url(forResource: "Towns", withExtension: "sqlite") else { throw .missing }
        database = try Database(url: url)
    }

    init(url: URL) throws(TownListError) {
        database = try Database(url: url)
    }

    /// Towns with a name, or a later word of it, that starts with the text. Biggest first, but a town called
    /// exactly that counts as much bigger, and one that begins so only in some other language as much smaller:
    /// East Jerusalem is "Östra Jerusalem" in Swedish, and a person who types "Ostr" means Ostrava.
    /// Of two that count the same, a whole town comes first.
    /// - Parameter start: where a drive begins. The farther a town lies from there, the less it counts.
    public func towns(
        matching text: String, near start: Coordinate? = nil, limit: Int = 20
    ) throws(TownListError) -> [Town] {
        let key = NameKey.fold(text)
        guard !key.isEmpty, limit > 0 else { return [] }
        func size(of town: Town) -> Double {
            Self.size(town.population, town.latitude, town.longitude, isPartOfCity: town.isPartOfCity, from: start)
        }

        // A town can reach the top by its size or by an exact match, so each is looked up on its own.
        var found: [Int: (town: Town, score: Double)] = [:]
        let exact = try towns("\(Self.columns) WHERE t.id IN (SELECT town FROM keys WHERE key = ?1)", [.text(key)])
        for town in exact where !Self.isOnlyLaterWord(key, of: town) {
            found[town.id] = (town, size(of: town) * Double(Self.exactMatchWeight * Self.ownNameWeight))
        }
        // The keys do not tell their language, so the names are looked at, from the first town on, until
        // enough of them begin so: all that follow count less.
        let order = try start.map { start throws(TownListError) in try towns(beginning: key, from: start) }
        var page: [Town] = []
        var (read, own) = (0, 0)
        repeat {
            if let order {
                let ids = order[read...].prefix(Self.pageSize).map(String.init).joined(separator: ",")
                page = try towns(
                    "\(Self.columns) WHERE t.id IN (SELECT value FROM json_each(?1))", [.text("[\(ids)]")])
            } else {
                page = try towns(
                    """
                    \(Self.columns) WHERE t.id IN (
                        SELECT id FROM towns WHERE id IN (SELECT town FROM keys WHERE key >= ?1 AND key < ?2)
                        ORDER BY population DESC, id LIMIT ?3 OFFSET ?4)
                    """,
                    [.text(key), .text(Self.upperBound(of: key)), .number(Self.pageSize), .number(read)])
            }
            for town in page where found[town.id] == nil {
                let isOwn = Self.hasOwnName(key, town)
                own += isOwn ? 1 : 0
                found[town.id] = (town, size(of: town) * Double(isOwn ? Self.ownNameWeight : 1))
            }
            read += page.count
        } while own < limit && page.count == Self.pageSize
        return found.values
            .sorted {
                ($1.score, $0.town.isPartOfCity ? 1 : 0, $0.town.id) < ($0.score, $1.town.isPartOfCity ? 1 : 0, $1.town.id)
            }
            .prefix(limit)
            .map(\.town)
    }

    /// The town a point is best named after, or `nil` when none is within reach.
    /// Distance is measured to the edge of a town, so a point inside a city is not named after a village.
    public func nearestTown(
        latitude: Double, longitude: Double, within kilometers: Double = 150
    ) throws(TownListError) -> Town? {
        guard latitude.isFinite, longitude.isFinite, kilometers.isFinite, kilometers >= 0,
              (-90...90).contains(latitude), (-180...180).contains(longitude)
        else { return nil }

        var best: (id: Int, edge: Double, population: Int)?
        let angle = min(kilometers / Self.earthRadius, .pi)
        let height = angle * 180 / .pi
        let south = latitude - height, north = latitude + height
        for (west, east) in Self.longitudeRanges(latitude: latitude, longitudes: longitude...longitude, angle: angle) {
            try database.query(
                """
                SELECT id, lat, lon, population FROM towns
                WHERE lat BETWEEN ?1 AND ?2 AND lon BETWEEN ?3 AND ?4 AND kind = 0
                """,
                [.number(Self.stored(south, .down)), .number(Self.stored(north, .up)),
                 .number(Self.stored(west, .down)), .number(Self.stored(east, .up))]
            ) { row in
                let distance = Self.distance(
                    latitude, longitude, Double(row.number(1)) / 10_000, Double(row.number(2)) / 10_000)
                guard distance <= kilometers else { return }
                let population = row.number(3)
                let edge = max(0, distance - Self.cityRadius * (Double(population) / 1000).squareRoot())
                if let best, (best.edge, -best.population, best.id) <= (edge, -population, row.number(0)) { return }
                best = (row.number(0), edge, population)
            }
        }
        guard let best else { return nil }
        return try towns("\(Self.columns) WHERE t.id = ?1", [.number(best.id)]).first
    }

    /// The whole town that is largest for its distance from a piece of road, and the point where the road is nearest
    /// to it. `nil` when none is within reach.
    /// - Parameter road: places so close together that the distance to the nearest is that to the road.
    func biggestTown(
        along road: [RoadPoint], within kilometers: Double, besides taken: Set<Int>
    ) throws(TownListError) -> (town: Town, nearest: RoadPoint, score: Double)? {
        guard let first = road.first else { return nil }
        // Counted on from the first place, so that a road over the date line stays in one piece.
        let easts = road.map { ($0.longitude - first.longitude).remainder(dividingBy: 360) }
        let latitudes = road.map(\.latitude)
        guard let south = latitudes.min(), let north = latitudes.max(), let west = easts.min(), let east = easts.max()
        else { return nil }

        var best: (id: Int, score: Double, nearest: Int)?
        let angle = kilometers / Self.earthRadius
        let height = angle * 180 / .pi
        let ranges = Self.longitudeRanges(
            latitude: max(abs(south), abs(north)), longitudes: first.longitude + west...first.longitude + east,
            angle: angle)
        for (west, east) in ranges {
            try database.query(
                """
                SELECT id, lat, lon, population FROM towns
                WHERE lat BETWEEN ?1 AND ?2 AND lon BETWEEN ?3 AND ?4 AND kind = 0
                """,
                [.number(Self.stored(south - height, .down)), .number(Self.stored(north + height, .up)),
                 .number(Self.stored(west, .down)), .number(Self.stored(east, .up))]
            ) { row in
                let population = Double(row.number(3))
                // Most towns are too small wherever they lie, which saves the look at all the places.
                if let best, population / Self.nearness <= best.score { return }
                guard !taken.contains(row.number(0)) else { return }
                let latitude = Double(row.number(1)) / 10_000, longitude = Double(row.number(2)) / 10_000
                // So near, the Earth is flat enough.
                let shrink = cos(latitude * .pi / 180)
                let townEast = (longitude - first.longitude).remainder(dividingBy: 360)
                var nearest = (index: 0, square: Double.infinity)
                for index in road.indices {
                    let up = latitudes[index] - latitude, across = (easts[index] - townEast) * shrink
                    let square = up * up + across * across
                    if square < nearest.square { nearest = (index, square) }
                }
                let distance = nearest.square.squareRoot() * .pi / 180 * Self.earthRadius
                let score = population / (Self.nearness + distance)
                guard distance <= kilometers, score > best?.score ?? -1 else { return }
                best = (row.number(0), score, nearest.index)
            }
        }
        guard let best, let town = try towns("\(Self.columns) WHERE t.id = ?1", [.number(best.id)]).first
        else { return nil }
        return (town, road[best.nearest], best.score)
    }

    /// For tests.
    func biggestTowns(_ count: Int) throws(TownListError) -> [Town] {
        try towns("\(Self.columns) ORDER BY t.population DESC, t.id LIMIT ?1", [.number(count)])
    }

    private func towns(_ sql: String, _ values: [Database.Value]) throws(TownListError) -> [Town] {
        var towns: [Town] = []
        try database.query(sql, values) { row in
            towns.append(Town(
                id: row.number(0), name: row.text(1) ?? "", czechName: row.text(2),
                region: row.text(3), czechRegion: row.text(4), countryCode: row.text(5) ?? "",
                latitude: Double(row.number(6)) / 10_000, longitude: Double(row.number(7)) / 10_000,
                timeZoneIdentifier: row.text(8) ?? "", population: row.number(9),
                isPartOfCity: row.number(10) != 0))
        }
        return towns
    }

    /// What a town counts before its name is looked at: its people, or with a start its people for the square of the
    /// way there. For the way alone, Kolkata would come before Kolín for someone who drives from Prague.
    private static func size(
        _ population: Int, _ latitude: Double, _ longitude: Double, isPartOfCity: Bool, from start: Coordinate?
    ) -> Double {
        guard let start else { return Double(population) }
        let distance = distance(start.latitude, start.longitude, latitude, longitude)
        let way = startNearness + distance
        return Double(population) / (way * way * (isPartOfCity || distance < ownCity ? partOfCityShare : 1))
    }

    /// The towns that begin so, largest for their distance from the start first. All are put in order before any is
    /// read whole, as a small town near the start comes before most larger ones.
    private func towns(beginning key: String, from start: Coordinate) throws(TownListError) -> [Int] {
        var found: [(id: Int, size: Double)] = []
        try database.query(
            """
            SELECT id, lat, lon, population, kind FROM towns
            WHERE id IN (SELECT town FROM keys WHERE key >= ?1 AND key < ?2)
            """,
            [.text(key), .text(Self.upperBound(of: key))]
        ) { row in
            let latitude = Double(row.number(1)) / 10_000, longitude = Double(row.number(2)) / 10_000
            let size = Self.size(row.number(3), latitude, longitude, isPartOfCity: row.number(4) != 0, from: start)
            found.append((row.number(0), size))
        }
        return found.sorted { ($1.size, $0.id) < ($0.size, $1.id) }.map(\.id)
    }

    /// The first text after every text that starts with `prefix`, in the byte order SQLite compares in.
    static func upperBound(of prefix: String) -> String {
        // No key holds U+10FFFF, which is not a letter, and nothing sorts after it.
        prefix + "\u{10FFFF}"
    }

    /// "budejovice" is a key of České Budějovice, but not its whole name.
    private static func isOnlyLaterWord(_ key: String, of town: Town) -> Bool {
        let names = foldedNames(town)
        return !names.contains(key) && names.contains { $0.hasSuffix(" " + key) }
    }

    /// Whether a word of the names that the app shows begins so.
    private static func hasOwnName(_ key: String, _ town: Town) -> Bool {
        foldedNames(town).contains { $0.hasPrefix(key) || $0.contains(" " + key) }
    }

    private static func foldedNames(_ town: Town) -> [String] {
        [town.name, town.czechName].compactMap(\.self).map(NameKey.fold)
    }

    /// The longitudes within reach, split in two where they cross the date line.
    private static func longitudeRanges(
        latitude: Double, longitudes: ClosedRange<Double>, angle: Double
    ) -> [(Double, Double)] {
        // Reaching a pole means reaching every longitude.
        guard abs(latitude) * .pi / 180 + angle < .pi / 2 else { return [(-180, 180)] }
        let width = asin(sin(angle) / cos(latitude * .pi / 180)) * 180 / .pi
        let west = longitudes.lowerBound - width, east = longitudes.upperBound + width
        if west < -180 { return [(-180, east), (west + 360, 180)] }
        if east > 180 { return [(west, 180), (-180, east - 360)] }
        return [(west, east)]
    }

    private static func stored(_ degrees: Double, _ rule: FloatingPointRoundingRule) -> Int {
        Int((degrees * 10_000).rounded(rule))
    }

    /// Great-circle distance in km.
    static func distance(_ latitude: Double, _ longitude: Double, _ other: Double, _ otherLongitude: Double) -> Double {
        let radians = Double.pi / 180
        let a = pow(sin((other - latitude) * radians / 2), 2)
            + cos(latitude * radians) * cos(other * radians) * pow(sin((otherLongitude - longitude) * radians / 2), 2)
        return 2 * earthRadius * asin(min(1, a.squareRoot()))
    }
}

/// Owns the SQLite connection, so that it is closed with the list. Used only from inside `TownList`.
private final class Database {
    enum Value {
        case text(String)
        case number(Int)
    }

    struct Row {
        let statement: OpaquePointer

        func number(_ column: Int32) -> Int {
            Int(sqlite3_column_int64(statement, column))
        }

        func text(_ column: Int32) -> String? {
            sqlite3_column_text(statement, column).map { String(cString: $0) }
        }
    }

    private let handle: OpaquePointer

    init(url: URL) throws(TownListError) {
        // `immutable` tells SQLite that the file never changes, so it needs no locks and no journal.
        let address = url.absoluteURL.absoluteString + "?immutable=1"
        var opened: OpaquePointer?
        let code = sqlite3_open_v2(address, &opened, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
        guard code == SQLITE_OK, let opened else {
            sqlite3_close(opened)
            throw .cannotOpen(code: code)
        }
        handle = opened
        // Opening reads nothing, so a damaged or wrong file only shows now.
        try query("SELECT 1 FROM towns, keys, regions, zones LIMIT 1", []) { _ in }
    }

    deinit {
        sqlite3_close(handle)
    }

    /// Values are always bound, never written into the SQL.
    func query(_ sql: String, _ values: [Value], row: (Row) -> Void) throws(TownListError) {
        var prepared: OpaquePointer?
        var code = sqlite3_prepare_v2(handle, sql, -1, &prepared, nil)
        defer { sqlite3_finalize(prepared) }
        guard code == SQLITE_OK, let statement = prepared else { throw .failed(code: code) }

        // Makes SQLite copy the text, which lives only as long as the call.
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() {
            let position = Int32(index + 1)
            code = switch value {
            case .text(let text): sqlite3_bind_text(statement, position, text, -1, transient)
            case .number(let number): sqlite3_bind_int64(statement, position, Int64(number))
            }
            guard code == SQLITE_OK else { throw .failed(code: code) }
        }

        while true {
            code = sqlite3_step(statement)
            guard code == SQLITE_ROW else { break }
            row(Row(statement: statement))
        }
        guard code == SQLITE_DONE else { throw .failed(code: code) }
    }
}
