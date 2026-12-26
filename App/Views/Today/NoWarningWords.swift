import Foundation
import WeatherFrogKit

/// What is said while there is no warning.
struct NoWarningWords: Sendable, Hashable {
    /// That there is none, where that is known.
    var none: String?
    /// Why it is not known, or when it was last checked.
    var rest: String?

    init(report: WarningReport?, checkedAt: Date?, timeZone: TimeZone) {
        let lastCheck = checkedAt.map {
            String(
                localized: "Official warnings last checked at \($0.formatted(.inZone(timeZone).hour().minute()))",
                comment: "The variable is a time of day.")
        }
        switch report?.coverage {
        case .available: (none, rest) = (String(localized: "No official warnings."), lastCheck)
        case .temporarilyUnavailable: rest = String(localized: "Official warnings are temporarily unavailable.")
        case .unsupported: rest = String(localized: "Official warnings are not available for this place.")
        case .unknown: rest = String(localized: "It is not known whether there are official warnings.")
        // They have expired, so only the time they were last received is left to say.
        case nil: rest = lastCheck
        }
    }

    var isEmpty: Bool { none == nil && rest == nil }
}
