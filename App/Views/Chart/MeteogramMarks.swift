import Charts
import SwiftUI
import WeatherFrogKit

/// What Swift Charts draws: night, grid, day lines, rain and the temperature line.
struct MeteogramMarks: View {
    let meteogram: Meteogram
    let plotWidth: CGFloat
    let dataHeight: CGFloat
    /// The upper end of the vertical scale, above 1 by the symbol row.
    let top: Double

    var body: some View {
        // Half a point on each side leaves 1 pt between two hours.
        let inset = 0.5 * meteogram.end.timeIntervalSince(meteogram.start) / plotWidth
        // The package has no lower limit for tiny rain.
        let lowest = 2 / dataHeight

        Chart {
            ForEach(meteogram.nights, id: \.start) { night in
                RectangleMark(
                    xStart: .value("Start", night.start), xEnd: .value("End", night.end),
                    yStart: .value("Bottom", 0.0), yEnd: .value("Top", top))
                    .foregroundStyle(Color(.night))
                    .accessibilityHidden(true)
            }
            ForEach(meteogram.temperatureTicks) { tick in
                RuleMark(y: .value("Temperature", tick.position))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color(.line))
                    .accessibilityHidden(true)
            }
            RuleMark(y: .value("Bottom", 0.0))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .foregroundStyle(Color(.softText).opacity(0.5))
                .accessibilityHidden(true)
            ForEach(meteogram.midnights, id: \.self) { midnight in
                RuleMark(
                    x: .value("Time", midnight),
                    yStart: .value("Bottom", 0.0), yEnd: .value("Top", 1.0))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color(.softText).opacity(0.5))
                    .accessibilityHidden(true)
            }
            ForEach(meteogram.bars) { bar in
                RectangleMark(
                    xStart: .value("Start", bar.start.addingTimeInterval(inset)),
                    xEnd: .value("End", bar.end.addingTimeInterval(-inset)),
                    yStart: .value("Bottom", 0.0), yEnd: .value("Rain", max(bar.height, lowest)))
                    .cornerRadius(1.5)
                    .foregroundStyle(Color(.rain))
                    .accessibilityHidden(true)
            }
            ForEach(meteogram.points) { point in
                LineMark(
                    x: .value("Time", point.date), y: .value("Temperature", point.position),
                    series: .value("Segment", point.segment))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(Color(.temperatureLine))
                    .accessibilityHidden(true)
            }
            // A line of one hour between two gaps would not show.
            ForEach(lonePoints) { point in
                PointMark(x: .value("Time", point.date), y: .value("Temperature", point.position))
                    .symbolSize(16)
                    .foregroundStyle(Color(.temperatureLine))
                    .accessibilityHidden(true)
            }
        }
        .chartXScale(domain: meteogram.start...meteogram.end, range: .plotDimension(padding: 0))
        .chartYScale(domain: 0...top, range: .plotDimension(padding: 0))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }

    private var lonePoints: [Meteogram.Point] {
        Dictionary(grouping: meteogram.points, by: \.segment).values.filter { $0.count == 1 }.flatMap { $0 }
    }
}
