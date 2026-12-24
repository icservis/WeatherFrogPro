import Foundation

/// A town from the list that comes with the app.
public struct Town: Sendable, Hashable, Codable, Identifiable {
    /// The GeoNames number, the same in every version of the list.
    public let id: Int
    /// The name used where there is no Czech one.
    public let name: String
    /// `nil` when Czech uses `name`.
    public let czechName: String?
    public let region: String?
    public let czechRegion: String?
    public let countryCode: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneIdentifier: String
    public let population: Int
    /// Missing in places saved before the list told this, and for whole towns.
    private let partOfCity: Bool?

    /// A district or quarter, not a town of its own.
    public var isPartOfCity: Bool { partOfCity == true }

    public init(
        id: Int, name: String, czechName: String?, region: String?, czechRegion: String?,
        countryCode: String, latitude: Double, longitude: Double, timeZoneIdentifier: String, population: Int,
        isPartOfCity: Bool = false
    ) {
        self.id = id
        self.name = name
        self.czechName = czechName
        self.region = region
        self.czechRegion = czechRegion
        self.countryCode = countryCode
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
        self.population = population
        partOfCity = isPartOfCity ? true : nil
    }

    public func name(in language: Locale.Language) -> String {
        Self.isCzech(language) ? czechName ?? name : name
    }

    public func region(in language: Locale.Language) -> String? {
        Self.isCzech(language) ? czechRegion ?? region : region
    }

    /// Where to ask for the weather of this town.
    public var coordinate: Coordinate? {
        Coordinate(latitude: latitude, longitude: longitude)
    }

    private static func isCzech(_ language: Locale.Language) -> Bool {
        language.languageCode == .czech
    }
}
