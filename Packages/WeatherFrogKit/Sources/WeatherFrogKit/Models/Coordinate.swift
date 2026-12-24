import Foundation

/// A place, rounded to 2 decimals (about 1 km), so small moves reuse the same forecast.
public struct Coordinate: Sendable, Hashable, Codable {
    public let latitude: Double
    public let longitude: Double

    public init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude)
        else { return nil }
        self.latitude = Self.rounded(latitude)
        self.longitude = Self.rounded(longitude)
    }

    /// Degrees and hemisphere, such as "48.21° N, 16.37° E".
    public func text(locale: Locale = .current) -> String {
        let style = FloatingPointFormatStyle<Double>(locale: locale).precision(.fractionLength(2))
        let north = abs(latitude).formatted(style)
        let east = abs(longitude).formatted(style)
        let first = latitude < 0
            ? String(localized: "\(north)° S", bundle: #bundle, locale: locale, comment: "Degrees of latitude, south.")
            : String(localized: "\(north)° N", bundle: #bundle, locale: locale, comment: "Degrees of latitude, north.")
        let second = longitude < 0
            ? String(localized: "\(east)° W", bundle: #bundle, locale: locale, comment: "Degrees of longitude, west.")
            : String(localized: "\(east)° E", bundle: #bundle, locale: locale, comment: "Degrees of longitude, east.")
        return "\(first), \(second)"
    }

    private static func rounded(_ value: Double) -> Double {
        let result = (value * 100).rounded() / 100
        return result == 0 ? 0 : result // turns -0 into 0
    }
}
