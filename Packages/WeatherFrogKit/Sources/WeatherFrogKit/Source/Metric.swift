import Foundation

/// Plain-value rules for turning an answer into our units and expiry times.
/// Never read `.value` before converting: the unit of an answer is not promised.
enum Metric {
    static func celsius(_ value: Measurement<UnitTemperature>) -> Double {
        value.converted(to: .celsius).value
    }

    static func metresPerSecond(_ value: Measurement<UnitSpeed>) -> Double {
        value.converted(to: .metersPerSecond).value
    }

    static func millimetres(_ value: Measurement<UnitLength>) -> Double {
        value.converted(to: .millimeters).value
    }

    static func metres(_ value: Measurement<UnitLength>) -> Double {
        value.converted(to: .meters).value
    }

    static func hectopascals(_ value: Measurement<UnitPressure>) -> Double {
        value.converted(to: .hectopascals).value
    }

    static func degrees(_ value: Measurement<UnitAngle>) -> Double {
        value.converted(to: .degrees).value
    }

    static func wind(
        speed: Measurement<UnitSpeed>, gust: Measurement<UnitSpeed>?, direction: Measurement<UnitAngle>
    ) -> Wind {
        Wind(speed: metresPerSecond(speed), gust: gust.map(metresPerSecond), direction: degrees(direction))
    }

    static func startOfHour(_ date: Date) -> Date {
        let hour: TimeInterval = 60 * 60
        return Date(timeIntervalSinceReferenceDate:
            (date.timeIntervalSinceReferenceDate / hour).rounded(.down) * hour)
    }

    /// An empty list of warnings carries no time of its own, so it lasts as long as the shortest other part.
    static func warningsExpiry(warnings: [Date], others first: Date, _ rest: Date...) -> Date {
        warnings.min() ?? rest.reduce(first, min)
    }
}
