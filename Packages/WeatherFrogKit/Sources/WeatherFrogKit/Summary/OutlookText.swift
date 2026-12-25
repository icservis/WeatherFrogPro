import Foundation

extension Outlook {
    /// The sentences in the language of the format's locale, the precipitation first, in one line.
    public func text(_ format: WeatherFormat) -> String {
        sentences(format).joined(separator: " ")
    }

    /// The same sentences apart, for a screen that would break the line within one of them.
    public func sentences(_ format: WeatherFormat) -> [String] {
        let words = Wording(for: format.locale)
        let sentences = [
            precipitation.map { text($0, format: format, words: words) },
            temperature.map { text($0, format: format, words: words) },
        ]
        return sentences.compactMap(\.self)
            // A 12-hour clock may end in a full stop of its own, as Czech "odp." does.
            .map { $0.hasSuffix("..") ? String($0.dropLast()) : $0 }
    }

    private func clock(_ date: Date, _ format: WeatherFormat) -> ClockTime {
        ClockTime(date, locale: format.locale, timeZone: timeZone)
    }

    private func text(_ part: Precipitation, format: WeatherFormat, words: Wording) -> String {
        switch part {
        case .stops(let date):
            let stop = clock(date, format)
            return if stop.takesVe {
                String(
                    localized: "outlook.stops.ve", defaultValue: "Stops at \(stop.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends at a time. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "outlook.stops", defaultValue: "Stops at \(stop.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends at a time.")
            }
        case .stopsAndReturns(let date, let from, let until):
            let stop = clock(date, format)
            let start = clock(from, format).text
            let end = clock(until, format).text
            return if stop.takesVe {
                String(
                    localized: "outlook.stopsBetween.ve",
                    defaultValue: "Stops at \(stop.text), back from \(start) to \(end).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends and returns for a while. Where Czech says \"ve\".")
            } else {
                String(
                    localized: "outlook.stopsBetween",
                    defaultValue: "Stops at \(stop.text), back from \(start) to \(end).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends, then returns for a while.")
            }
        case .stopsThenReturns(let date, let again):
            let stop = clock(date, format)
            let back = clock(again, format)
            return switch (stop.takesVe, back.takesVe) {
            case (false, false):
                String(
                    localized: "outlook.stopsBack", defaultValue: "Stops at \(stop.text), back at \(back.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends and returns past midnight.")
            case (true, false):
                String(
                    localized: "outlook.stopsBack.veStop", defaultValue: "Stops at \(stop.text), back at \(back.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends and returns past midnight. Czech says \"ve\" before the first time.")
            case (false, true):
                String(
                    localized: "outlook.stopsBack.veBack", defaultValue: "Stops at \(stop.text), back at \(back.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends and returns past midnight. Czech says \"ve\" before the second time.")
            case (true, true):
                String(
                    localized: "outlook.stopsBack.veBoth", defaultValue: "Stops at \(stop.text), back at \(back.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends and returns past midnight. Czech says \"ve\" before both times.")
            }
        case .stopsTomorrow(let date):
            let stop = clock(date, format)
            return if stop.takesVe {
                String(
                    localized: "outlook.stopsTomorrow.ve", defaultValue: "Stops tomorrow at \(stop.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends tomorrow. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "outlook.stopsTomorrow", defaultValue: "Stops tomorrow at \(stop.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Rain or snow ends tomorrow.")
            }
        case .stopsOn(let date):
            return stopsOn(weekday: weekday(date), words: words)
        case .staysWet:
            return String(
                localized: "It stays wet.", bundle: words.bundle, locale: words.locale,
                comment: "No end of the rain or snow in sight.")
        case .showersPossible(let until):
            let time = clock(until, format).text
            return String(
                localized: "Showers possible until \(time).", bundle: words.bundle, locale: words.locale,
                comment: "Rain is forecast for this hour but none is observed.")
        case .snowPossible(let until):
            let time = clock(until, format).text
            return String(
                localized: "Snow possible until \(time).", bundle: words.bundle, locale: words.locale,
                comment: "Snow is forecast for this hour but none is observed.")
        case .dryUntil(let date):
            let time = clock(date, format).text
            return String(
                localized: "Dry until \(time).", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before this time.")
        case .dryUntilTomorrow:
            return String(
                localized: "Dry until tomorrow.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before tomorrow.")
        case .dryUntilDay(let date):
            return dryUntil(weekday: weekday(date), words: words)
        case .dryForDays(let count):
            return String(
                localized: "Dry for the next \(count) days.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow for this many days after today.")
        }
    }

    private func text(_ part: Temperature, format: WeatherFormat, words: Wording) -> String {
        switch part {
        case .tomorrow(let high):
            let degrees = format.temperature(high)
            return String(
                localized: "Up to \(degrees) tomorrow.", bundle: words.bundle, locale: words.locale,
                comment: "Tomorrow's highest temperature.")
        case .warmest(let date):
            let time = clock(date, format)
            return if time.takesVe {
                String(
                    localized: "outlook.warmest.ve", defaultValue: "Warmest at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Today's warmest hour still to come. Used where Czech says \"ve\".")
            } else {
                String(
                    localized: "outlook.warmest", defaultValue: "Warmest at \(time.text).",
                    bundle: words.bundle, locale: words.locale,
                    comment: "Today's warmest hour still to come.")
            }
        case .midnight(let temperature):
            let degrees = format.temperature(temperature)
            return String(
                localized: "\(degrees) by midnight.", bundle: words.bundle, locale: words.locale,
                comment: "The temperature at the end of today.")
        }
    }

    /// 1 is Sunday, as in `Calendar`.
    private func weekday(_ date: Date) -> Int {
        LocalHours.calendar(timeZone).component(.weekday, from: date)
    }

    // Czech needs the case of each weekday, so every day has its own sentence.
    private func stopsOn(weekday: Int, words: Wording) -> String {
        switch weekday {
        case 1:
            String(
                localized: "Stops on Sunday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Sunday.")
        case 2:
            String(
                localized: "Stops on Monday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Monday.")
        case 3:
            String(
                localized: "Stops on Tuesday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Tuesday.")
        case 4:
            String(
                localized: "Stops on Wednesday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Wednesday.")
        case 5:
            String(
                localized: "Stops on Thursday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Thursday.")
        case 6:
            String(
                localized: "Stops on Friday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Friday.")
        default:
            String(
                localized: "Stops on Saturday.", bundle: words.bundle, locale: words.locale,
                comment: "Rain or snow ends on Saturday.")
        }
    }

    private func dryUntil(weekday: Int, words: Wording) -> String {
        switch weekday {
        case 1:
            String(
                localized: "Dry until Sunday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Sunday.")
        case 2:
            String(
                localized: "Dry until Monday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Monday.")
        case 3:
            String(
                localized: "Dry until Tuesday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Tuesday.")
        case 4:
            String(
                localized: "Dry until Wednesday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Wednesday.")
        case 5:
            String(
                localized: "Dry until Thursday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Thursday.")
        case 6:
            String(
                localized: "Dry until Friday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Friday.")
        default:
            String(
                localized: "Dry until Saturday.", bundle: words.bundle, locale: words.locale,
                comment: "No rain or snow before Saturday.")
        }
    }
}
