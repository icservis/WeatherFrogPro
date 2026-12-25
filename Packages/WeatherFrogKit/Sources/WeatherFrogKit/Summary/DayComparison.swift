import Foundation

/// How a day differs from the day before it, by the highs as they are shown.
public struct DayComparison: Sendable, Hashable {
    public enum Change: Sendable, Hashable {
        /// Degrees in the shown unit.
        case warmer(Int)
        case colder(Int)
        case same
    }

    public let change: Change
    /// The start of the day compared with.
    public let previous: Date
    public let timeZone: TimeZone

    /// `nil` when `days` does not hold the day before.
    public init?(day: DayForecast, days: [DayForecast], timeZone: TimeZone, unit: TemperatureUnit) {
        let calendar = LocalHours.calendar(timeZone)
        guard let before = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: day.date)),
              let other = days.first(where: { calendar.isDate($0.date, inSameDayAs: before) })
        else { return nil }
        // Both rounded before subtracting, so that the sum on screen is right.
        let difference = unit.value(celsius: day.high).rounded() - unit.value(celsius: other.high).rounded()
        guard let degrees = Int(exactly: difference) else { return nil }
        change = degrees > 0 ? .warmer(degrees) : degrees < 0 ? .colder(-degrees) : .same
        // A day before one that begins at 01:00 is found at 01:00 too, though it began at midnight.
        previous = calendar.startOfDay(for: before)
        self.timeZone = timeZone
    }

    /// "today" when the day before is today at `now`, else its weekday.
    public func text(_ format: WeatherFormat, now: Date) -> String {
        let words = Wording(for: format.locale)
        let calendar = LocalHours.calendar(timeZone)
        // 0 stands for today, 1 to 7 for Sunday to Saturday, as in `Calendar`.
        let day = calendar.isDate(previous, inSameDayAs: now) ? 0 : calendar.component(.weekday, from: previous)
        return switch change {
        case .warmer(let count): warmer("\(format.scaleNumber(Double(count)))°", than: day, words: words)
        case .colder(let count): colder("\(format.scaleNumber(Double(count)))°", than: day, words: words)
        case .same: same(as: day, words: words)
        }
    }

    private func warmer(_ degrees: String, than day: Int, words: Wording) -> String {
        switch day {
        case 0:
            String(
                localized: "\(degrees) warmer than today", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of today.")
        case 1:
            String(
                localized: "\(degrees) warmer than Sunday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Sunday.")
        case 2:
            String(
                localized: "\(degrees) warmer than Monday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Monday.")
        case 3:
            String(
                localized: "\(degrees) warmer than Tuesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Tuesday.")
        case 4:
            String(
                localized: "\(degrees) warmer than Wednesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Wednesday.")
        case 5:
            String(
                localized: "\(degrees) warmer than Thursday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Thursday.")
        case 6:
            String(
                localized: "\(degrees) warmer than Friday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Friday.")
        default:
            String(
                localized: "\(degrees) warmer than Saturday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Saturday.")
        }
    }

    private func colder(_ degrees: String, than day: Int, words: Wording) -> String {
        switch day {
        case 0:
            String(
                localized: "\(degrees) colder than today", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of today.")
        case 1:
            String(
                localized: "\(degrees) colder than Sunday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Sunday.")
        case 2:
            String(
                localized: "\(degrees) colder than Monday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Monday.")
        case 3:
            String(
                localized: "\(degrees) colder than Tuesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Tuesday.")
        case 4:
            String(
                localized: "\(degrees) colder than Wednesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Wednesday.")
        case 5:
            String(
                localized: "\(degrees) colder than Thursday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Thursday.")
        case 6:
            String(
                localized: "\(degrees) colder than Friday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Friday.")
        default:
            String(
                localized: "\(degrees) colder than Saturday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high against that of Saturday.")
        }
    }

    private func same(as day: Int, words: Wording) -> String {
        switch day {
        case 0:
            String(
                localized: "The same as today", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of today.")
        case 1:
            String(
                localized: "The same as Sunday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Sunday.")
        case 2:
            String(
                localized: "The same as Monday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Monday.")
        case 3:
            String(
                localized: "The same as Tuesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Tuesday.")
        case 4:
            String(
                localized: "The same as Wednesday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Wednesday.")
        case 5:
            String(
                localized: "The same as Thursday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Thursday.")
        case 6:
            String(
                localized: "The same as Friday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Friday.")
        default:
            String(
                localized: "The same as Saturday", bundle: words.bundle, locale: words.locale,
                comment: "The day's high equals that of Saturday.")
        }
    }
}
