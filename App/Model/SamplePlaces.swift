#if SAMPLE_WEATHER
import Foundation
import WeatherFrogKit

/// Made-up lists of real towns, with the same numbers as the town list.
enum SamplePlaces {
    static func book(_ kind: String?, first: String?) -> PlaceBook {
        var book = PlaceBook()
        guard kind != "none" else { return book }
        let named = ["prague": prague, "oslo": oslo, "longyearbyen": longyearbyen, "sydney": sydney]
        if let first = first.flatMap({ named[$0] }).flatMap(Place.init(town:)) {
            book.pin(first)
        }
        let pinned = kind == "many" ? [prague, oslo, brno, reykjavik, tokyo, springfieldMissouri] : [prague, oslo]
        let recent = kind == "many" ? [springfieldMassachusetts, sydney, longyearbyen] : [longyearbyen, sydney]
        for place in pinned.compactMap(Place.init(town:)) {
            book.pin(place)
        }
        for (age, place) in recent.compactMap(Place.init(town:)).enumerated() {
            book.use(place, at: .now.addingTimeInterval(Double(-age) * 60))
        }
        return book
    }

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
    private static let springfieldMissouri = Town(
        id: 4409896, name: "Springfield", czechName: nil, region: "Missouri", czechRegion: nil,
        countryCode: "US", latitude: 37.2153, longitude: -93.2982, timeZoneIdentifier: "America/Chicago",
        population: 170_188)
    private static let springfieldMassachusetts = Town(
        id: 4951788, name: "Springfield", czechName: nil, region: "Massachusetts", czechRegion: nil,
        countryCode: "US", latitude: 42.1015, longitude: -72.5898, timeZoneIdentifier: "America/New_York",
        population: 154_341)
}
#endif
