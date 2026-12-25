import Foundation

/// One thing worth ringing for: a spell of unpleasant weather, or a warning from a weather service.
public struct WeatherAlert: Sendable, Hashable, Codable {
    public enum Kind: String, Sendable, Hashable, Codable, CaseIterable {
        case rain, heavyRain, snow, heavySnow, thunderstorm, ice, stormWind, officialWarning
    }

    /// Spells of different families are counted apart. Within one family a spell gives one alert.
    enum Family: String, Sendable, Hashable, Codable {
        case falling, storm, ice, wind, warning
    }

    struct Opening: Sendable, Hashable, Codable {
        let kind: Kind
        let level: Int
    }

    /// Named after the worst hour.
    public let kind: Kind
    /// From 1 to 4, the worst. In 2014 a person chose how much should ring:
    /// 1 rang only on "High" (light rain and snow), 2 from "Middle" on (rain and snow),
    /// 3 already on "Low" (thunder). 4 is new, for what is worse than any symbol of 2014.
    public let level: Int
    /// For an official warning, which names no time, the moment it was looked at.
    public let start: Date
    /// `nil` when the forecast does not show the end, or not within 12 hours.
    public let end: Date?
    /// The end, or how far the forecast shows the spell when it does not show the end.
    let lastKnown: Date
    /// The first hour of the highest level.
    public let worstAt: Date
    /// What the spell begins with, when that is milder than its worst hour.
    let opening: Opening?
    /// The highest level of the hours that have begun, which a person can see. 0 before the start.
    let levelSoFar: Int
    /// Sum of what the sentence speaks of, in mm: rain, melted snow, or both.
    public let amount: Double?
    /// The same from the worst hour on.
    let amountFromWorst: Double?
    /// The strongest gust in m/s.
    public let gust: Double?
    public let warning: OfficialWarning?

    init(
        kind: Kind, level: Int, start: Date, end: Date? = nil, lastKnown: Date? = nil, worstAt: Date? = nil,
        opening: Opening? = nil, levelSoFar: Int = 0, amount: Double? = nil, amountFromWorst: Double? = nil,
        gust: Double? = nil, warning: OfficialWarning? = nil
    ) {
        self.kind = kind
        self.level = level
        self.start = start
        self.end = end
        self.lastKnown = lastKnown ?? end ?? start
        self.worstAt = worstAt ?? start
        self.opening = opening
        self.levelSoFar = levelSoFar
        self.amount = amount
        self.amountFromWorst = amountFromWorst ?? amount
        self.gust = gust
        self.warning = warning
    }

    var family: Family {
        switch kind {
        case .rain, .heavyRain, .snow, .heavySnow: .falling
        case .thunderstorm: .storm
        case .ice: .ice
        case .stormWind: .wind
        case .officialWarning: .warning
        }
    }

    /// The same alert, said from its worst hour on. It keeps its opening, as what is there before.
    var fromItsWorst: WeatherAlert {
        WeatherAlert(
            kind: kind, level: level, start: worstAt, end: end, lastKnown: lastKnown, worstAt: worstAt,
            opening: opening, levelSoFar: levelSoFar, amount: amountFromWorst, gust: gust, warning: warning)
    }

    /// Rain that begins with a thunderstorm or with ice is not worth a second alert.
    func covers(_ other: WeatherAlert) -> Bool {
        [.storm, .ice].contains(family) && other.family == .falling
            && start <= other.start && other.start < lastKnown
    }
}
