import SwiftUI
import WeatherFrogKit

/// The weekday on a line of its own. Some languages write it small within a sentence.
enum WeekdayName {
    static func text(_ date: Date, timeZone: TimeZone, locale: Locale? = nil) -> String {
        var style = Date.FormatStyle.inZone(timeZone).weekday(.wide)
        if let locale { style.locale = locale }
        style.capitalizationContext = .beginningOfSentence
        return date.formatted(style)
    }
}

/// The hour alone, under a line of hours: "9", not "09" or "9 Uhr", and "9 AM" where the clock has twelve.
enum HourName {
    static func text(_ date: Date, timeZone: TimeZone, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // Some places are half an hour off, so their hours need their minutes.
        guard calendar.component(.minute, from: date) == 0 else {
            return HourLabel.text(date, locale: locale, timeZone: timeZone)
        }
        switch locale.hourCycle {
        case .oneToTwelve, .zeroToEleven:
            return date.formatted(.inZone(timeZone).hour().locale(locale))
        case .zeroToTwentyThree, .oneToTwentyFour:
            return calendar.component(.hour, from: date).formatted(.number.locale(locale))
        @unknown default:
            return date.formatted(.inZone(timeZone).hour().locale(locale))
        }
    }
}

/// The name of a day in the list of the coming days.
enum DayName {
    static func isToday(_ date: Date, now: Date, timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.isDate(date, inSameDayAs: now)
    }

    /// "Tomorrow", else the weekday, for a line of its own.
    static func following(_ date: Date, now: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
              calendar.isDate(date, inSameDayAs: tomorrow) else { return WeekdayName.text(date, timeZone: timeZone) }
        return String(localized: "Tomorrow", comment: "Over the parts of the next day.")
    }

    /// "Today", else the short weekday, with a capital also where the language writes it small.
    static func short(_ date: Date, now: Date, timeZone: TimeZone) -> Text {
        if isToday(date, now: now, timeZone: timeZone) { return Text("Today") }
        return Text(verbatim: weekday(date, timeZone: timeZone))
    }

    /// The same where the name is measured.
    static func shortText(_ date: Date, now: Date, timeZone: TimeZone) -> String {
        isToday(date, now: now, timeZone: timeZone)
            ? String(localized: "Today") : weekday(date, timeZone: timeZone)
    }

    private static func weekday(_ date: Date, timeZone: TimeZone) -> String {
        let name = date.formatted(.inZone(timeZone).weekday(.abbreviated))
        return name.prefix(1).localizedUppercase + name.dropFirst()
    }
}

extension DayPart.Name {
    var title: LocalizedStringResource {
        switch self {
        case .morning: "Morning"
        case .day: LocalizedStringResource("Day", comment: "The part of the day between morning and evening.")
        case .evening: "Evening"
        }
    }
}
