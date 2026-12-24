import SwiftUI
import WeatherFrogKit

// The rows around the curve. Each places its items by the chart's own scale.

extension Meteogram {
    /// The marks that have room next to each other, from the first one on.
    fileprivate static func spaced(_ marks: [Mark], scale: MeteogramScale, by minimum: CGFloat) -> [Mark] {
        var last = -CGFloat.infinity
        return marks.filter { mark in
            let x = scale.x(mark.date)
            // Half a point of slack, so that rounding does not drop every other mark.
            guard x - last >= minimum - 0.5 else { return false }
            last = x
            return true
        }
    }
}

/// Weekday and day number to the right of each midnight, with the day line beside it.
struct MeteogramDayHeader: View {
    let midnights: [Date]
    let timeZone: TimeZone
    let scale: MeteogramScale
    let height: CGFloat

    @ScaledMetric(relativeTo: .caption) private var labelWidth = 48

    var body: some View {
        ForEach(midnights, id: \.self) { midnight in
            let x = scale.x(midnight)
            Rectangle()
                .fill(Color(.softText).opacity(0.5))
                .frame(width: 1, height: height)
                .position(x: x, y: scale.frame.minY - height / 2)
            if scale.frame.maxX - x >= labelWidth {
                Text(verbatim: midnight.formatted(.inZone(timeZone).weekday(.abbreviated).day()))
                    .font(.caption.bold())
                    .foregroundStyle(Color(.ink))
                    .lineLimit(1)
                    .frame(width: labelWidth, height: height, alignment: .leading)
                    .position(x: x + 5 + labelWidth / 2, y: scale.frame.minY - height / 2)
            }
        }
    }
}

struct MeteogramSymbolRow: View {
    let marks: [Meteogram.Mark]
    let scale: MeteogramScale
    let height: CGFloat

    let spacing: CGFloat

    var body: some View {
        ForEach(shownMarks) { mark in
            WeatherSymbol(name: mark.symbolName)
                .font(.title3)
                .position(x: scale.x(mark.date), y: scale.frame.minY + height / 2)
        }
    }

    private var shownMarks: [Meteogram.Mark] { Meteogram.spaced(marks, scale: scale, by: spacing) }
}

/// An arrow pointing where the wind blows to, and its speed.
struct MeteogramWindRow: View {
    let marks: [Meteogram.Mark]
    let scale: MeteogramScale
    let height: CGFloat

    let spacing: CGFloat

    @Environment(\.weatherFormat) private var format

    var body: some View {
        ForEach(shownMarks) { mark in
            HStack(spacing: 2) {
                Image(systemName: "arrow.up")
                    .fontWeight(.semibold)
                    // The direction says where the wind comes from.
                    .rotationEffect(.degrees(mark.wind.direction + 180))
                Text(verbatim: format.windParts(mark.wind.speed).value)
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(Color(.ink))
            .fixedSize()
            .position(x: scale.x(mark.date), y: scale.frame.maxY + height / 2)
        }
    }

    private var shownMarks: [Meteogram.Mark] { Meteogram.spaced(marks, scale: scale, by: spacing) }
}

/// A sign above each spell of snow or sleet, so that it is not told from rain by colour.
struct MeteogramSnowGlyphs: View {
    let bars: [Meteogram.Bar]
    let scale: MeteogramScale

    private struct Spell: Identifiable {
        let symbol: String
        let start: Date
        var end: Date
        var height: Double

        var id: Date { start }
    }

    var body: some View {
        ForEach(spells) { spell in
            Image(systemName: spell.symbol)
                .font(.caption2.bold())
                .foregroundStyle(Color(.rain))
                .position(
                    x: (scale.x(spell.start) + scale.x(spell.end)) / 2,
                    y: scale.y(spell.height) - 9)
        }
    }

    private var spells: [Spell] {
        var spells: [Spell] = []
        for bar in bars {
            guard let symbol = bar.kind.chartSymbol else { continue }
            if let last = spells.last, last.symbol == symbol, last.end == bar.start {
                spells[spells.count - 1].end = bar.end
                spells[spells.count - 1].height = max(last.height, bar.height)
            } else {
                spells.append(Spell(symbol: symbol, start: bar.start, end: bar.end, height: bar.height))
            }
        }
        return spells
    }
}

extension PrecipitationKind {
    /// `nil` for what the plain bar already says.
    var chartSymbol: String? {
        switch self {
        case .snow: "snowflake"
        case .sleet, .mixed: "cloud.sleet"
        case .hail: "cloud.hail"
        case .rain, .none, .unknown: nil
        }
    }
}

/// Temperatures at the leading side, rain amounts at the trailing side.
struct MeteogramTickLabels: View {
    let temperatureTicks: [Meteogram.TemperatureTick]
    let rainTicks: [Meteogram.RainTick]
    let scale: MeteogramScale
    let leadingWidth: CGFloat
    let trailingWidth: CGFloat

    @ScaledMetric(relativeTo: .caption2) private var labelHeight = 12
    @Environment(\.weatherFormat) private var format

    var body: some View {
        ForEach(spacedTemperatures) { tick in
            Text(verbatim: "\(format.scaleNumber(Double(tick.value)))°")
                .foregroundStyle(Color(.softText))
                .font(.caption2)
                .monospacedDigit()
                .frame(width: leadingWidth - 5, alignment: .trailing)
                .position(x: scale.frame.minX - 5 - (leadingWidth - 5) / 2, y: scale.y(tick.position))
        }
        ForEach(spacedRain) { tick in
            Text(verbatim: format.scaleNumber(tick.value))
                .foregroundStyle(Color(.rain))
                .font(.caption2.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: trailingWidth - 3, alignment: .leading)
                .position(x: scale.frame.maxX + 3 + (trailingWidth - 3) / 2, y: scale.y(tick.position))
        }
    }

    private var spacedTemperatures: [Meteogram.TemperatureTick] {
        var last = -CGFloat.infinity
        return temperatureTicks.filter { tick in
            let height = scale.dataHeight * tick.position
            guard height - last >= labelHeight else { return false }
            last = height
            return true
        }
    }

    /// From the largest down, so that the top of a downpour keeps its number.
    private var spacedRain: [Meteogram.RainTick] {
        var last = CGFloat.infinity
        return rainTicks.reversed().filter { tick in
            let height = scale.dataHeight * tick.position
            guard last - height >= labelHeight else { return false }
            last = height
            return true
        }
    }
}

extension LocalizedStringResource {
    /// Snow as a kind of precipitation. The condition "Snow" is another word in some languages.
    static var snowfallKind: LocalizedStringResource {
        LocalizedStringResource("precipitation.snow", defaultValue: "Snow", comment: "Snow as a kind of precipitation, a noun.")
    }
}

/// The units, each named once.
struct MeteogramCaption: View {
    let bars: [Meteogram.Bar]
    @Environment(\.weatherFormat) private var format

    var body: some View {
        HStack(spacing: 10) {
            Text("Wind in \(format.windParts(0).unit)", comment: "Chart caption. The unit of the wind speeds.")
            if format.rainUnit == .inches {
                // A key of its own: a language may need another form of the word after "in".
                Text("Rain in inches", comment: "Chart caption. The rain scale and bars are in inches.")
            } else {
                Text("Rain in \(format.rainSymbol)", comment: "Chart caption. The unit of the rain scale and bars.")
            }
            if bars.contains(where: { $0.kind == .snow }) {
                Label { Text(LocalizedStringResource.snowfallKind) } icon: { Image(systemName: "snowflake") }
            }
            if bars.contains(where: { $0.kind == .sleet || $0.kind == .mixed }) {
                Label("Sleet", systemImage: "cloud.sleet")
            }
            if bars.contains(where: { $0.kind == .hail }) {
                Label("Hail", systemImage: "cloud.hail")
            }
        }
        .labelStyle(.titleAndIcon)
        .font(.caption2)
        .foregroundStyle(Color(.softText))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityElement(children: .combine)
    }
}
