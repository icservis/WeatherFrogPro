import Foundation

/// Where the wind comes from, to the nearest of eight directions.
public enum WindFrom: Sendable, Hashable, CaseIterable {
    case calm
    case north, northEast, east, southEast, south, southWest, west, northWest

    /// Slower wind than this, in m/s, has no direction worth naming.
    private static let calmBelow = 0.5

    /// `nil` when speed or direction is not a number.
    public init?(_ wind: Wind) {
        guard wind.speed.isFinite, wind.direction.isFinite else { return nil }
        if wind.speed < Self.calmBelow {
            self = .calm
            return
        }
        var degrees = wind.direction.truncatingRemainder(dividingBy: 360)
        if degrees < 0 { degrees += 360 }
        // The cases after `calm` go round clockwise, 45 degrees each.
        self = Self.allCases[1 + Int((degrees + 22.5) / 45) % 8]
    }

    public func text(locale: Locale = .current) -> String {
        let words = Wording(for: locale)
        return switch self {
        case .calm:
            String(
                localized: "Calm", bundle: words.bundle, locale: words.locale,
                comment: "No wind to speak of.")
        case .north:
            String(
                localized: "Wind from the north", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the north.")
        case .northEast:
            String(
                localized: "Wind from the north-east", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the north-east.")
        case .east:
            String(
                localized: "Wind from the east", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the east.")
        case .southEast:
            String(
                localized: "Wind from the south-east", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the south-east.")
        case .south:
            String(
                localized: "Wind from the south", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the south.")
        case .southWest:
            String(
                localized: "Wind from the south-west", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the south-west.")
        case .west:
            String(
                localized: "Wind from the west", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the west.")
        case .northWest:
            String(
                localized: "Wind from the north-west", bundle: words.bundle, locale: words.locale,
                comment: "The wind blows from the north-west.")
        }
    }
}
