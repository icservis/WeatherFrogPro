import Foundation

/// Hours in a row in which something falls.
public struct WetSpell: Sendable, Hashable, Identifiable {
    public let start: Date
    public let end: Date
    /// Sum over the hours, water equivalent in mm.
    public let amount: Double
    /// Sum over the hours, depth of new snow in mm.
    public let snowfall: Double
    /// The highest chance of any hour.
    public let chance: Double
    /// `mixed` when the hours differ.
    public let kind: PrecipitationKind

    public var id: Date { start }

    /// Every run of hours with an amount above zero, in order. A dry or a missing hour ends one.
    public static func spells(in hours: [HourForecast]) -> [WetSpell] {
        var runs: [[HourForecast]] = []
        for hour in LocalHours.ordered(hours) where hour.precipitationAmount > 0 {
            if let last = runs.last?.last, hour.date <= LocalHours.end(of: last) {
                runs[runs.count - 1].append(hour)
            } else {
                runs.append([hour])
            }
        }
        return runs.compactMap(WetSpell.init)
    }

    private init?(hours: [HourForecast]) {
        guard let first = hours.first, let last = hours.last else { return nil }
        start = first.date
        end = LocalHours.end(of: last)
        amount = hours.reduce(0) { $0 + $1.precipitationAmount }
        snowfall = hours.reduce(0) { $0 + $1.snowfall }
        chance = hours.map(\.precipitationChance).max() ?? 0
        kind = hours.allSatisfy { $0.precipitation == first.precipitation } ? first.precipitation : .mixed
    }
}
