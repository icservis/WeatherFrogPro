import Foundation
import WeatherFrogKit

/// How a place is named, in the language of the device.
enum PlaceText {
    static func name(_ place: Place) -> String {
        let language = Locale.current.language
        return switch place.kind {
        case .town(let town): town.name(in: language)
        case .pin(_, let name, let near): name ?? near?.name(in: language) ?? String(localized: "Marked place")
        case .here(let near): near?.name(in: language) ?? String(localized: "My location")
        }
    }

    /// Region and country.
    static func area(of town: Town) -> String {
        let country = Locale.current.localizedString(forRegionCode: town.countryCode) ?? town.countryCode
        return [town.region(in: Locale.current.language), country].compactMap(\.self).formatted(.list(type: .and, width: .narrow))
    }

    static func area(of place: Place) -> String? {
        switch place.kind {
        case .town(let town): area(of: town)
        case .pin(_, _, let near), .here(let near): near.map(area(of:))
        }
    }

    /// The names that more than one of the places has.
    static func sharedNames(_ places: [Place]) -> Set<String> {
        Set(Dictionary(grouping: places, by: name).filter { $0.value.count > 1 }.keys)
    }
}
