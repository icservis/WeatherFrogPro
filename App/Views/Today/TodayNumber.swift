import SwiftUI
import WeatherFrogKit

/// The big temperature with high and low beside it, and the small one in the pinned header.
struct TodayNumber: View {
    let temperature: Double?
    let figures: TemperatureFigures
    /// `nil` where the page shows high and low elsewhere.
    let range: DayRange?
    let stage: Stage
    let palette: Palette
    let format: WeatherFormat
    /// The measured size of high and low.
    @Binding var reach: CGSize

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let motion = Motion(stage: stage)
        let tall = figures.big.height
        let small = figures.docked.height
        TemperatureFigureView(figure: figures.big, palette: palette, stage: stage)
            .accessibilityElement()
            .accessibilityLabel(temperature.map { Text(verbatim: format.spokenTemperature($0)) } ?? Text(verbatim: ""))
            .accessibilityHidden(temperature == nil)
            .follows { motion.figure(tall, $0) }
        TemperatureFigureView(figure: figures.docked, palette: palette, stage: stage)
            .accessibilityHidden(true)
            .follows { motion.docked(small, over: tall, $0) }
        if let range {
            let pose = motion.reach(reach, beside: figures.big, isMirrored: layoutDirection == .rightToLeft)
            DayRangeView(range: range, format: format, isStacked: true)
                .foregroundStyle(Color(palette.range))
                .onGeometryChange(for: CGSize.self) { $0.size } action: { reach = $0 }
                .follows(pose)
        }
    }
}

extension Motion {
    /// Where high and low stand, for the points scrolled. In a language that runs from the right the ring is on
    /// the other side, so they stand clear of the whole number.
    func reach(
        _ size: CGSize, beside figure: TemperatureFigure, isMirrored: Bool
    ) -> @Sendable (CGFloat) -> Pose {
        let edge = isMirrored ? figure.width + 6 : figure.degree.minX + 2
        return { [height = figure.height, ring = isMirrored ? 0 : figure.degree.maxY] scrolled in
            range(
                beside: height, under: ring, x: min(edge, stage.line - size.width), size: size.height, scrolled)
        }
    }
}

/// The highest and the lowest temperature of the day.
struct DayRange: Hashable {
    let high: Double
    let low: Double
}

struct DayRangeView: View {
    let range: DayRange
    let format: WeatherFormat
    let isStacked: Bool
    /// Where the page sets its own instead of the system's title size.
    var fontSize: CGFloat?

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 24))
        layout {
            Reach(symbol: "arrow.up", text: format.temperature(range.high), fontSize: fontSize)
            Reach(symbol: "arrow.down", text: format.temperature(range.low), fontSize: fontSize)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(
            "Low \(format.spokenTemperature(range.low)), high \(format.spokenTemperature(range.high))",
            comment: "Lowest and highest temperature of a day, in that order."))
    }
}

private struct Reach: View {
    let symbol: String
    let text: String
    let fontSize: CGFloat?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let fontSize { set(fontSize) } else { usual }
    }

    private func set(_ size: CGFloat) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.5, weight: .semibold))
                .frame(width: size * 0.69)
            Text(verbatim: text)
                .font(.system(size: size, weight: .semibold))
                .tracking(-0.02 * size)
        }
        .fixedSize()
        .frame(height: (size * 1.3).rounded())
    }

    private var usual: some View {
        HStack(spacing: typeSize.isAccessibilitySize ? 8 : 3) {
            Image(systemName: symbol)
                .imageScale(.small)
                .font(typeSize.isAccessibilitySize ? .body.weight(.semibold) : .system(size: 13, weight: .semibold))
                .frame(minWidth: 15)
            Text(verbatim: text)
                .font(.title2.weight(.semibold))
                .tracking(-0.44)
        }
        .frame(minHeight: 28)
    }
}
