import Foundation

/// In words, when the forecast was made that a widget goes on with after its expiry.
public struct MadeTime: Sendable, Hashable {
    /// "Forecast from 23:24", without a stop.
    public let text: String
    /// "23:24" or "11:24 PM".
    public let clock: String
    /// "11 PM" on a 12-hour clock, for where the minutes have no room: the hour that had begun. Never without its half
    /// of the day, or an evening would read as this morning.
    public let shortClock: String

    public init(_ date: Date, timeZone: TimeZone, format: WeatherFormat) {
        let words = Wording(for: format.locale)
        let time = ClockTime(date, locale: format.locale, timeZone: timeZone)
        text = if time.takesZe {
            String(
                localized: "widget.madeAt.ze", defaultValue: "Forecast from \(time.text)",
                bundle: words.bundle, locale: words.locale,
                comment: "On a widget that shows an old forecast: when it was made. Used where Czech says \"ze\".")
        } else {
            String(
                localized: "widget.madeAt", defaultValue: "Forecast from \(time.text)",
                bundle: words.bundle, locale: words.locale,
                comment: "On a widget that shows an old forecast: when it was made.")
        }
        clock = time.text
        let isTwelve = format.locale.hourCycle == .oneToTwelve || format.locale.hourCycle == .zeroToEleven
        shortClock = isTwelve
            ? date.formatted(Date.FormatStyle(
                locale: format.locale, calendar: LocalHours.calendar(timeZone), timeZone: timeZone).hour())
            : time.text
    }
}
