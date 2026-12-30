import Foundation

extension RoadSummary {
    /// The sentence in the language of the format's locale, with the times of the clocks along the road.
    public func text(_ format: WeatherFormat) -> String {
        let sentence = sentence(format, words: Wording(for: format.locale))
        // A 12-hour clock may end in a full stop of its own, as Czech "odp." does.
        return sentence.hasSuffix("..") ? String(sentence.dropLast()) : sentence
    }

    private func sentence(_ format: WeatherFormat, words: Wording) -> String {
        guard let first = parts.first else {
            return String(
                localized: "road.allDry", defaultValue: "Dry all the way.", bundle: words.bundle, locale: words.locale,
                comment: "A drive: no rain, snow or fog at any stop.")
        }
        let kinds = kinds(of: first, words)
        let what = kinds.prefix(1).uppercased(with: words.locale) + kinds.dropFirst()
        var clock = SentenceClock(last: leaving.roughly, zone: startZone, locale: format.locale)
        let (from, to) = clock.times(of: first)
        guard let second = parts.dropFirst().first else {
            return String(
                localized: "road.part", defaultValue: "\(what), \(from) to \(to).",
                bundle: words.bundle, locale: words.locale,
                comment: "A drive: the kinds of weather, then from when to when one drives through them.")
        }
        let (again, until) = clock.times(of: second)
        // In whichever order they come again.
        if Set(first.kinds) == Set(second.kinds) {
            return String(
                localized: "road.partTwice", defaultValue: "\(what), \(from) to \(to) and \(again) to \(until).",
                bundle: words.bundle, locale: words.locale,
                comment: "A drive: the kinds of weather, then the two times when one drives through them.")
        }
        let other = self.kinds(of: second, words)
        return String(
            localized: "road.parts", defaultValue: "\(what), \(from) to \(to), and \(other), \(again) to \(until).",
            bundle: words.bundle, locale: words.locale,
            comment: "A drive: kinds of weather with their times, then other kinds later on the way with theirs.")
    }

    private func kinds(of part: Part, _ words: Wording) -> String {
        let names = part.kinds.map { name($0, words) }
        return switch names.count {
        case 3:
            String(
                localized: "road.three", defaultValue: "\(names[0]), \(names[1]) and \(names[2])",
                bundle: words.bundle, locale: words.locale, comment: "Three kinds of weather on a drive.")
        case 2:
            String(
                localized: "road.two", defaultValue: "\(names[0]) and \(names[1])",
                bundle: words.bundle, locale: words.locale, comment: "Two kinds of weather on a drive.")
        default: names.joined()
        }
    }

    /// In small letters, as it may stand within the sentence.
    private func name(_ kind: RoadHazard, _ words: Wording) -> String {
        switch kind {
        // Never in a part.
        case .dry: ""
        case .fog:
            String(
                localized: "road.fog", defaultValue: "fog", bundle: words.bundle, locale: words.locale,
                comment: "A kind of weather on a drive, in small letters.")
        case .rain:
            String(
                localized: "road.rain", defaultValue: "rain", bundle: words.bundle, locale: words.locale,
                comment: "A kind of weather on a drive, in small letters.")
        case .snow:
            String(
                localized: "road.snow", defaultValue: "snow", bundle: words.bundle, locale: words.locale,
                comment: "A kind of weather on a drive, in small letters.")
        case .ice:
            String(
                localized: "road.ice", defaultValue: "freezing rain", bundle: words.bundle, locale: words.locale,
                comment: "A kind of weather on a drive, in small letters.")
        case .storm:
            String(
                localized: "road.storm", defaultValue: "storms", bundle: words.bundle, locale: words.locale,
                comment: "A drive: thunderstorms, hail, tropical storms or hurricanes, in small letters.")
        }
    }
}

/// Writes the times of one sentence, each by the clock at its place, as long as they can be read one after the other.
/// Where the clocks are put back on the way, the one from before goes on, or rain would end before it begins.
private struct SentenceClock {
    /// The time told last, or that of leaving.
    private var last: Date
    /// In seconds from GMT.
    private var offset: Int
    private let locale: Locale

    init(last: Date, zone: TimeZone, locale: Locale) {
        self.last = last
        offset = zone.secondsFromGMT(for: last)
        self.locale = locale
    }

    mutating func times(of part: RoadSummary.Part) -> (from: String, to: String) {
        let start = part.start.roughly
        let local = part.startZone.secondsFromGMT(for: start)
        // The next part may take the clock of its place again, if it still seems to come later.
        let isLater = shown(start, local) > shown(last, offset)
        let from = text(start, isLater ? local : max(offset, local))
        // A drive of two minutes would else end when it begins.
        let end = max(part.end.roughly, start.addingTimeInterval(5 * 60))
        // Within a part never, as it would seem shorter than it is.
        return (from, text(end, max(offset, part.endZone.secondsFromGMT(for: end))))
    }

    /// With its day where it comes a day or more after the time before it, and would be taken for an earlier one.
    private mutating func text(_ date: Date, _ newOffset: Int) -> String {
        let isDayLater = shown(date, newOffset).timeIntervalSince(shown(last, offset)) >= 24 * LocalHours.length
        (last, offset) = (date, newOffset)
        let zone = TimeZone(secondsFromGMT: newOffset) ?? .gmt
        let time = ClockTime(date, locale: locale, timeZone: zone).text
        guard isDayLater else { return time }
        return date.formatted(Date.FormatStyle(locale: locale, timeZone: zone).weekday(.abbreviated)) + " " + time
    }

    /// What a clock shows, to be compared only with another one.
    private func shown(_ date: Date, _ offset: Int) -> Date { date.addingTimeInterval(TimeInterval(offset)) }
}
