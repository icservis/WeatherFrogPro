#if DEBUG
import Foundation
import WeatherFrogKit

/// Made-up lists of real towns, with the same numbers as the town list.
enum SamplePlaces {
    static func book(_ kind: String?, first: String?) -> PlaceBook {
        var book = PlaceBook()
        guard kind != "none" else { return book }
        if let first = first.flatMap({ named[$0] }).flatMap(Place.init(town:)) {
            book.pin(first)
        }
        let pinned = switch kind {
        case "many": [prague, oslo, brno, reykjavik, tokyo, springfieldMissouri]
        case "moods": [prague, seville, oslo, longyearbyen, sydney, brno, reykjavik, tokyo]
        case "twenty": [prague, oslo, longyearbyen, seville, brno, tokyo, springfieldMissouri] + more
        default: [prague, oslo]
        }
        let recent = switch kind {
        case "many": [springfieldMassachusetts, sydney, longyearbyen]
        case "twenty": [sydney, reykjavik, springfieldMassachusetts]
        case "moods": [Town]()
        default: [longyearbyen, sydney]
        }
        for place in pinned.compactMap(Place.init(town:)) {
            book.pin(place)
        }
        if kind == "twenty", let hut = Coordinate(latitude: 49.43, longitude: 14.02) {
            // A pin of one's own, second in the list, so that it can be renamed.
            book.pin(Place(kind: .pin(id: UUID(), name: "Cottage", near: prague), coordinate: hut))
            book.movePinned(fromOffsets: [book.pinned.count - 1], toOffset: 2)
        }
        for (age, place) in recent.compactMap(Place.init(town:)).enumerated() {
            book.use(place, at: .now.addingTimeInterval(Double(-age) * 60))
        }
        return book
    }

    /// Enough to fill the list. The first has a long name.
    private static let more = [
        ("Brandýs nad Labem-Stará Boleslav", 50.18, 14.66), ("Kolín", 50.03, 15.2), ("Tábor", 49.41, 14.66),
        ("Písek", 49.31, 14.15), ("Zlín", 49.22, 17.67), ("Opava", 49.94, 17.9), ("Cheb", 50.08, 12.37),
        ("Most", 50.5, 13.64), ("Louny", 50.36, 13.8),
    ].enumerated().map { index, town in
        Town(
            id: 9_000_000 + index, name: town.0, czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
            latitude: town.1, longitude: town.2, timeZoneIdentifier: "Europe/Prague", population: 1)
    }

    /// The towns that `-place` can name.
    private static let named = [
        "prague": prague, "oslo": oslo, "longyearbyen": longyearbyen, "sydney": sydney, "seville": seville,
        "brno": brno, "reykjavik": reykjavik, "tokyo": tokyo,
    ]

    /// The town of that name, as `-place` and `SampleMood.townKey` write it.
    static func town(_ key: String) -> Town? { named[key] }

    private static let prague = Town(
        id: 3067696, name: "Prague", czechName: "Praha", region: "Prague", czechRegion: "Hlavní město Praha",
        countryCode: "CZ", latitude: 50.088, longitude: 14.4208, timeZoneIdentifier: "Europe/Prague",
        population: 1_165_581)
    private static let brno = Town(
        id: 3078610, name: "Brno", czechName: nil, region: "South Moravian", czechRegion: "Jihomoravský kraj",
        countryCode: "CZ", latitude: 49.1952, longitude: 16.608, timeZoneIdentifier: "Europe/Prague",
        population: 404_296)
    private static let oslo = Town(
        id: 3143244, name: "Oslo", czechName: nil, region: "Oslo", czechRegion: nil,
        countryCode: "NO", latitude: 59.9127, longitude: 10.7461, timeZoneIdentifier: "Europe/Oslo",
        population: 1_082_575)
    private static let longyearbyen = Town(
        id: 2729907, name: "Longyearbyen", czechName: nil, region: "Svalbard", czechRegion: "Špicberky",
        countryCode: "SJ", latitude: 78.2233, longitude: 15.6469, timeZoneIdentifier: "Arctic/Longyearbyen",
        population: 2_368)
    private static let sydney = Town(
        id: 2147714, name: "Sydney", czechName: nil, region: "New South Wales", czechRegion: "Nový Jižní Wales",
        countryCode: "AU", latitude: -33.8678, longitude: 151.2073, timeZoneIdentifier: "Australia/Sydney",
        population: 5_638_830)
    private static let reykjavik = Town(
        id: 3413829, name: "Reykjavík", czechName: nil, region: "Capital Region", czechRegion: "Höfuðborgarsvæðið",
        countryCode: "IS", latitude: 64.1355, longitude: -21.8954, timeZoneIdentifier: "Atlantic/Reykjavik",
        population: 118_918)
    private static let tokyo = Town(
        id: 1850147, name: "Tokyo", czechName: "Tokio", region: "Tokyo", czechRegion: "Tokio",
        countryCode: "JP", latitude: 35.6895, longitude: 139.6917, timeZoneIdentifier: "Asia/Tokyo",
        population: 9_733_276)
    private static let seville = Town(
        id: 2510911, name: "Sevilla", czechName: nil, region: "Andalusia", czechRegion: "Andalusie",
        countryCode: "ES", latitude: 37.3828, longitude: -5.9732, timeZoneIdentifier: "Europe/Madrid",
        population: 686_741)
    private static let springfieldMissouri = Town(
        id: 4409896, name: "Springfield", czechName: nil, region: "Missouri", czechRegion: nil,
        countryCode: "US", latitude: 37.2153, longitude: -93.2982, timeZoneIdentifier: "America/Chicago",
        population: 170_188)
    private static let springfieldMassachusetts = Town(
        id: 4951788, name: "Springfield", czechName: nil, region: "Massachusetts", czechRegion: nil,
        countryCode: "US", latitude: 42.1015, longitude: -72.5898, timeZoneIdentifier: "America/New_York",
        population: 154_341)
}

#if SAMPLE_WEATHER
extension SamplePlaces {
    /// `-sampleMood`, the mood of the opened place; with `-place here`, of every place without one.
    static var mood: SampleMood? {
        UserDefaults.standard.string(forKey: "sampleMood").flatMap(SampleMood.init)
    }

    /// Where the clock starts without `-sampleNow`: one time for the whole list of moods, else the mood's own.
    static var startMoment: Date? {
        if UserDefaults.standard.string(forKey: "samplePlaces").map(["moods", "twenty"].contains) == true {
            return try? Date("2026-06-12T13:41:00Z", strategy: .iso8601)
        }
        return mood?.moment
    }

    /// The places with a mood of their own: each in the list of moods, and the opened one, which wins.
    static func spots(_ kind: String?, opened: String?) -> [Coordinate: SampleSpot] {
        var moods: [(town: Town, mood: SampleMood)] = []
        if kind == "moods" || kind == "twenty" {
            moods = [
                (prague, .sun), (seville, .heat), (oslo, .rain), (longyearbyen, .frostDay), (sydney, .clearNight),
                (brno, .cloud), (reykjavik, .fog), (tokyo, .severe),
            ]
        }
        if let mood, let town = opened.flatMap({ named[$0] }) {
            moods.append((town, mood))
        }
        var spots: [Coordinate: SampleSpot] = [:]
        for (town, mood) in moods {
            let zone = TimeZone(identifier: town.timeZoneIdentifier)
            guard let place = town.coordinate, let zone else { continue }
            spots[place] = SampleSpot(mood: mood, timeZone: zone)
        }
        return spots
    }
}
#endif
#endif
