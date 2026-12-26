import SwiftUI
import WeatherFrogKit

/// Wind and the smaller numbers of the present weather, in the column beside the ten days.
struct WindAndValues: View {
    let headline: Headline
    let plan: SheetPlan
    let type: WideType
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        let isNarrow = plan.stage.isNarrow
        let values = WeatherValue.all(headline, format: format)
        VStack(alignment: .leading, spacing: plan.nowGap) {
            if headline.wind.speed.isFinite {
                WideWind(wind: headline.wind, isNarrow: isNarrow, type: type, palette: palette, format: format)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: plan.nowGap) {
                let columns = Self.columns(values, isNarrow: isNarrow, width: plan.stage.valuesWidth, type: type)
                ForEach(Array(stride(from: 0, to: values.count, by: columns)), id: \.self) { start in
                    GridRow {
                        // What is left of the width stands in equal parts behind each value.
                        ForEach(values[start..<min(start + columns, values.count)]) { value in
                            ValueCell(
                                value: value, palette: palette, name: type.body.font,
                                number: .system(size: 20 * type.scale, weight: .medium),
                                unit: .system(size: 15 * type.scale, weight: .medium))
                                .fixedSize()
                                .frame(height: Self.row * type.scale, alignment: .top)
                            Color.clear
                                .gridCellUnsizedAxes(.vertical)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .frame(width: plan.stage.valuesWidth, alignment: .topLeading)
        // Together they take their place in the order of what is read.
        .accessibilityElement(children: .contain)
    }

    /// Height of a value with its name.
    private static let row: CGFloat = 46

    /// Three beside each other, or two where the column is narrow or the text large.
    private static func columns(_ values: [WeatherValue], isNarrow: Bool, width: CGFloat, type: WideType) -> Int {
        guard !isNarrow else { return 2 }
        let (number, unit) = (GraphFont(size: 20, weight: .medium), GraphFont(size: 15, weight: .medium))
        let widths = values.map { value in
            let sign = value.unit.map { 4 + unit.width($0) } ?? 0
            return max(
                type.body.width(String(localized: value.name)), type.scale * (number.width(value.text) + sign))
        }
        let columns = (0..<3).map { column in
            stride(from: column, to: widths.count, by: 3).map { widths[$0] }.max() ?? 0
        }
        return columns.reduce(8, +) > width ? 2 : 3
    }

    /// The height without air between the rows.
    static func height(_ headline: Headline, stage: WideStage, type: WideType, format: WeatherFormat) -> CGFloat {
        let values = WeatherValue.all(headline, format: format)
        let columns = columns(values, isNarrow: stage.isNarrow, width: stage.valuesWidth, type: type)
        let rows = CGFloat((values.count + columns - 1) / columns)
        let wind: CGFloat = headline.wind.speed.isFinite ? (stage.isNarrow ? 63 : 86) : 0
        return (stage.isNarrow ? wind * type.scale : max(wind, 80 * type.scale)) + rows * row * type.scale
    }
}

private struct WideWind: View {
    let wind: Wind
    let isNarrow: Bool
    let type: WideType
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        let from = WindFrom(wind)
        HStack(spacing: 14) {
            // Without a direction there is nothing to draw.
            if !isNarrow, let from {
                WindRose(wind: wind, isCalm: from == .calm, palette: palette, look: .small)
            }
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if let from { Text(from.line(locale: format.locale)) } else { Text("Wind") }
                }
                .modifier(WideLabel(type: type, palette: palette))
                if isNarrow {
                    // The gusts beside the speed, or under it where they do not fit.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            speed
                            gusts
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            speed
                            gusts
                        }
                    }
                } else {
                    speed
                    gusts
                }
            }
        }
        .frame(minHeight: isNarrow ? 0 : 86)
        .accessibilityElement(children: .combine)
    }

    private var speed: some View {
        let speed = format.windParts(wind.speed)
        return UnitText(
            value: speed.value, unit: speed.unit, unitFont: .system(size: 17 * type.scale, weight: .medium))
            .font(.system(size: 34 * type.scale))
            .tracking(-1.19 * type.scale)
            .foregroundStyle(Color(palette.ink))
            .lineLimit(1)
            .fixedSize()
            .frame(height: 44 * type.scale)
            // Drawn nearer to the line over it than to the gusts.
            .offset(y: -3.5 * type.scale)
            .accessibilityLabel(format.spokenWindSpeed(wind.speed))
    }

    @ViewBuilder private var gusts: some View {
        if let gust = wind.gust, gust.isFinite {
            Text("Gusts \(format.windSpeed(gust))", comment: "Chart readout: speed of wind gusts.")
                .modifier(WideLabel(type: type, palette: palette))
                .accessibilityLabel(Text(
                    "Gusts \(format.spokenWindSpeed(gust))", comment: "Chart readout: speed of wind gusts."))
        }
    }
}

private struct WideLabel: ViewModifier {
    let type: WideType
    let palette: Palette

    func body(content: Content) -> some View {
        content
            .font(type.body.font)
            .tracking(-0.255)
            .foregroundStyle(Color(palette.ink2))
            .lineLimit(1)
            .fixedSize()
            .frame(height: 19 * type.scale)
    }
}
