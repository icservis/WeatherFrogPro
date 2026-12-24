import Charts
import SwiftUI
import WeatherFrogKit

/// The chart with its rows. Holds the selection, so that pointing does not rebuild the numbers.
struct MeteogramPlot: View {
    let meteogram: Meteogram
    let timeZone: TimeZone
    let size: CGSize
    let pinned: Date?

    @State private var selection: Date?
    @Environment(\.weatherFormat) private var format

    @ScaledMetric(relativeTo: .caption2) private var headerHeight = 18
    @ScaledMetric(relativeTo: .caption2) private var symbolRowHeight = 30
    @ScaledMetric(relativeTo: .caption2) private var windRowHeight = 22
    @ScaledMetric(relativeTo: .caption2) private var captionHeight = 18
    @ScaledMetric(relativeTo: .caption2) private var leadingWidth = 30
    @ScaledMetric(relativeTo: .caption2) private var shortRainWidth = 22
    /// Room for "0.05".
    @ScaledMetric(relativeTo: .caption2) private var longRainWidth = 30

    /// One spacing for symbols and wind, so that both rows thin out to the same hours.
    @ScaledMetric(relativeTo: .caption2) private var markSpacing = 34

    var body: some View {
        let trailingWidth = format.rainUnit == .inches ? longRainWidth : shortRainWidth
        let plotWidth = max(size.width - leadingWidth - trailingWidth, 1)
        let plotHeight = max(size.height - headerHeight - windRowHeight - captionHeight, symbolRowHeight + 1)
        // The plot holds the symbol row too, so that night runs behind it. Temperature and rain
        // keep the positions 0…1 below it.
        let dataHeight = plotHeight - symbolRowHeight
        let point = (selection ?? pinned).flatMap { meteogram.point(at: $0) }

        VStack(spacing: 0) {
            MeteogramMarks(
                meteogram: meteogram, plotWidth: plotWidth, dataHeight: dataHeight, top: plotHeight / dataHeight)
                .chartXSelection(value: $selection)
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        if let anchor = proxy.plotFrame {
                            let scale = MeteogramScale(
                                frame: geometry[anchor], start: meteogram.start, end: meteogram.end,
                                dataHeight: dataHeight)
                            ZStack(alignment: .topLeading) {
                                MeteogramDayHeader(
                                    midnights: meteogram.midnights, timeZone: timeZone, scale: scale,
                                    height: headerHeight)
                                MeteogramSymbolRow(
                                    marks: meteogram.marks, scale: scale, height: symbolRowHeight, spacing: markSpacing)
                                MeteogramWindRow(
                                    marks: meteogram.marks, scale: scale, height: windRowHeight, spacing: markSpacing)
                                MeteogramSnowGlyphs(bars: meteogram.bars, scale: scale)
                                MeteogramTickLabels(
                                    temperatureTicks: meteogram.temperatureTicks, rainTicks: meteogram.rainTicks,
                                    scale: scale, leadingWidth: leadingWidth, trailingWidth: trailingWidth)
                                if let point {
                                    MeteogramReadout(
                                        point: point, timeZone: timeZone, scale: scale, chartWidth: size.width,
                                        leadingWidth: leadingWidth)
                                }
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
                .padding(.top, headerHeight)
                .padding(.bottom, windRowHeight)
                .padding(.leading, leadingWidth)
                .padding(.trailing, trailingWidth)
                .contentShape(.rect)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        let share = min(max((location.x - leadingWidth) / plotWidth, 0), 1)
                        selection = meteogram.start.addingTimeInterval(
                            share * meteogram.end.timeIntervalSince(meteogram.start))
                    case .ended:
                        selection = nil
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(MeteogramSummary.text(meteogram, timeZone: timeZone, format: format)))
                .accessibilityChartDescriptor(MeteogramAudioGraph(meteogram: meteogram, timeZone: timeZone, format: format))
                .accessibilitySortPriority(1)
                .overlay {
                    MeteogramSpokenMarks(
                        meteogram: meteogram, timeZone: timeZone, leadingWidth: leadingWidth, plotWidth: plotWidth)
                }

            MeteogramCaption(bars: meteogram.bars)
                .frame(height: captionHeight)
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
    }
}

/// Where a time and a height of the chart are on screen.
struct MeteogramScale {
    let frame: CGRect
    let start: Date
    let end: Date
    /// The height of the positions 0…1, which is the plot without the symbol row.
    let dataHeight: CGFloat

    func x(_ date: Date) -> CGFloat {
        frame.minX + frame.width * date.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    func y(_ position: Double) -> CGFloat { frame.maxY - dataHeight * position }
}
