import Foundation

extension FormatStyle where Self == Date.FormatStyle {
    /// A style that reads the clock and calendar of one place. Only for `formatted(_:)`:
    /// `Text(_:format:)` puts the device's own time zone in its place.
    static func inZone(_ timeZone: TimeZone) -> Self {
        Date.FormatStyle(timeZone: timeZone)
    }
}
