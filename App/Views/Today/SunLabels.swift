import Foundation
import WeatherFrogKit

/// The day at the place around a moment.
struct LocalDay {
    let interval: DateInterval

    init(_ moment: Date, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // The Gregorian calendar has a day around every date; the fallback only avoids a force unwrap.
        interval = calendar.dateInterval(of: .day, for: moment)
            ?? DateInterval(start: calendar.startOfDay(for: moment), duration: 24 * 3600)
    }

    func contains(_ date: Date) -> Bool { date >= interval.start && date < interval.end }
}

/// The sun's times of one day in words. What the forecast leaves out is `nil`.
struct SunLabels {
    let sunrise, sunset: String?
    /// "16 h 18 min", and the same as a sentence.
    let length, daylight: String?
    /// Instead of times: the sun stays up or down.
    let wholeDay: String?

    /// - Parameter kind: what the sun really does that day. Without it, times that are only missing would
    ///   read as polar night.
    init(_ sun: SunTimes, kind: SunArc.Kind, timeZone: TimeZone, locale: Locale) {
        let style = Date.FormatStyle.inZone(timeZone).hour().minute()
        sunrise = sun.sunrise?.formatted(style)
        sunset = sun.sunset?.formatted(style)
        let light = Daylight(sun)
        switch light {
        case .length(let hours, let minutes):
            length = String(localized: "\(hours) h \(minutes) min", comment: "A length of time: hours, then minutes.")
            daylight = light?.text(locale: locale)
            wholeDay = nil
        case .polarDay, .polarNight:
            (length, daylight) = (nil, nil)
            wholeDay = kind == .rises ? nil : light?.text(locale: locale)
        case nil:
            (length, daylight, wholeDay) = (nil, nil, nil)
        }
    }
}
