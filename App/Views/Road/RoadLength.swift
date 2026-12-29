import Foundation
import WeatherFrogKit

/// How long the road takes and how far it is, in words. The service only estimates the time, so it comes in steps of
/// five minutes.
struct RoadLength: Sendable, Hashable {
    let hours, minutes: Int
    /// In miles where roads are measured in them.
    let distance: String
    private let locale: Locale

    init(_ road: Road, _ format: WeatherFormat) {
        let whole = max(1, Int((road.duration / 300).rounded())) * 5
        (hours, minutes) = whole.quotientAndRemainder(dividingBy: 60)
        let parts = format.visibilityParts(road.length)
        distance = "\(parts.value)\u{a0}\(parts.unit)"
        locale = format.locale
    }

    var text: String { about(time) }

    /// With the units of time spelled out.
    var spoken: String {
        about(Duration.seconds(hours * 3600 + minutes * 60).formatted(
            .units(allowed: [.hours, .minutes], width: .wide).locale(locale)))
    }

    private func about(_ time: String) -> String {
        String(
            localized: "About \(time), \(distance)",
            comment: "How long a drive takes and how far it is, as in: About 4 h 55 min, 440 km")
    }

    private var time: String {
        if hours == 0 { return String(localized: "\(minutes) min", comment: "A length of time in minutes.") }
        if minutes == 0 { return String(localized: "\(hours) h", comment: "A length of time in hours.") }
        return String(localized: "\(hours) h \(minutes) min", comment: "A length of time: hours, then minutes.")
    }
}
