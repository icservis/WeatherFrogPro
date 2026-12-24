import Foundation
import WeatherFrogKit

/// One line about the sun on a day, or nothing when the forecast does not say.
struct SunText {
    let line: LocalizedStringResource?

    init(day: DayForecast, hours: [HourForecast], timeZone: TimeZone) {
        let style = Date.FormatStyle.inZone(timeZone).hour().minute()
        let sunrise = day.sun.sunrise?.formatted(style)
        let sunset = day.sun.sunset?.formatted(style)
        line = switch (sunrise, sunset) {
        case (let rise?, let set?):
            LocalizedStringResource("Sunrise \(rise), sunset \(set)", comment: "The times of sunrise and sunset, in that order.")
        case (let rise?, nil):
            LocalizedStringResource("Sunrise \(rise)", comment: "The variable is a time of day.")
        case (nil, let set?):
            LocalizedStringResource("Sunset \(set)", comment: "The variable is a time of day.")
        case (nil, nil): Self.wholeDay(day, hours: hours, timeZone: timeZone)
        }
    }

    /// Without sunrise and sunset, only the hours of the day can tell day from night.
    private static func wholeDay(_ day: DayForecast, hours: [HourForecast], timeZone: TimeZone) -> LocalizedStringResource? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let end = calendar.date(byAdding: .day, value: 1, to: day.date) else { return nil }
        let daylight = hours.filter { $0.date >= day.date && $0.date < end }.map(\.isDaylight)
        if daylight.isEmpty { return nil }
        if daylight.allSatisfy({ !$0 }) { return "Sun stays down" }
        if daylight.allSatisfy({ $0 }) { return "Sun stays up" }
        return nil
    }
}
