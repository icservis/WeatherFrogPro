/// The one kind of weather that gives a piece of road its colour, from the least to the worst.
public enum RoadHazard: Sendable, Hashable, Comparable, CaseIterable {
    case dry, fog, rain, snow
    /// Freezing rain.
    case ice
    /// A thunderstorm or hail.
    case storm

    init(_ hour: HourForecast) {
        guard Self.isFalling(hour) else {
            self = hour.condition == .fog ? .fog : .dry
            return
        }
        self = switch hour.condition {
        case .thunderstorm, .severeStorm, .hail: .storm
        case .freezingRain: .ice
        // Sleet by the rule of the alerts alone: it is snow when some of it stays on the ground.
        case .sleet: AlertRules.isSnow(hour) ? .snow : .rain
        default: AlertRules.isSnow(hour) || Falling(hour.condition) == .snow ? .snow : .rain
        }
    }

    /// By the bar of `Outlook`, or by the word of the service, whose sign stands on the map: a road must not be called
    /// dry beside a sign of rain. As for `signedHours`, the word counts only when the amount is not written as zero.
    private static func isFalling(_ hour: HourForecast) -> Bool {
        if Outlook.isWet(hour) { return true }
        guard Falling(hour.condition) != .none else { return false }
        return !hour.condition.mayBeNothing || !(hour.precipitationAmount < leastAmount)
    }

    /// From here on 0.1 mm is written. The colour must not depend on the unit that a person reads.
    private static let leastAmount = 0.05
}
