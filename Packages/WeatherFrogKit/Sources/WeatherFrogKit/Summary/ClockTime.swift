import Foundation

/// A time of day at a place, in the hour cycle of a locale.
struct ClockTime {
    let text: String
    /// Czech says "ve" instead of "v" before some hours, going by the hour as shown.
    let takesVe: Bool
    /// And "ze" instead of "z".
    let takesZe: Bool

    /// Hours spoken as dvě, tři, čtyři, dvanáct, třináct, čtrnáct, dvacet and its compounds.
    private static let veHours: Set<Int> = [2, 3, 4, 12, 13, 14, 20, 21, 22, 23]
    /// Those, and šest, sedm, šestnáct and sedmnáct.
    private static let zeHours = veHours.union([6, 7, 16, 17])

    init(_ date: Date, locale: Locale, timeZone: TimeZone) {
        let calendar = LocalHours.calendar(timeZone)
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let shown: Int
        switch locale.hourCycle {
        case .zeroToEleven, .oneToTwelve:
            var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone).hour()
            // Some places are half an hour off, so their hours do not start on the hour.
            if minute != 0 { style = style.minute() }
            text = date.formatted(style)
            shown = locale.hourCycle == .oneToTwelve && hour % 12 == 0 ? 12 : hour % 12
        default:
            text = date.formatted(
                Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone).hour().minute())
            shown = hour
        }
        takesVe = Self.veHours.contains(shown)
        takesZe = Self.zeHours.contains(shown)
    }
}
