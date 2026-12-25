import Foundation

/// How long the sun is up on one day.
public enum Daylight: Sendable, Hashable {
    case length(hours: Int, minutes: Int)
    case polarDay
    case polarNight

    /// `nil` when the times do not tell. See `SunTimes` for what a missing time means.
    public init?(_ sun: SunTimes) {
        switch (sun.sunrise, sun.noon, sun.sunset) {
        case let (sunrise?, _, sunset?) where sunset > sunrise:
            let minutes = Int((sunset.timeIntervalSince(sunrise) / 60).rounded())
            self = .length(hours: minutes / 60, minutes: minutes % 60)
        case (nil, .some, nil):
            self = .polarDay
        case (nil, nil, nil):
            self = .polarNight
        default:
            return nil
        }
    }

    public func text(locale: Locale = .current) -> String {
        let words = Wording(for: locale)
        return switch self {
        case .length(let hours, let minutes):
            String(
                localized: "Daylight \(hours) h \(minutes) min", bundle: words.bundle, locale: words.locale,
                comment: "Time from sunrise to sunset.")
        case .polarDay:
            String(
                localized: "The sun does not set", bundle: words.bundle, locale: words.locale,
                comment: "Polar day.")
        case .polarNight:
            String(
                localized: "The sun does not rise", bundle: words.bundle, locale: words.locale,
                comment: "Polar night.")
        }
    }
}
