import SwiftUI
import WeatherFrogKit

/// The big temperature of a wide page. It stands still, so unlike the phone's it has nothing to follow.
struct WideFigure: View {
    let figure: TemperatureFigure
    let palette: Palette

    var body: some View {
        ZStack(alignment: .topLeading) {
            FigurePaint(path: figure.outline, scale: figure.height / Stage.figureHeight, palette: palette)
            FigurePaint(path: figure.ring, scale: figure.height / Stage.figureHeight, palette: palette)
        }
        .frame(width: figure.width, height: figure.height, alignment: .topLeading)
        // Digits run from left to right in every language.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// High and low beside it, at one of two sizes.
struct WideRange: View {
    let range: DayRange
    let format: WeatherFormat
    let isSmall: Bool

    @ScaledMetric(relativeTo: .title2) private var large: CGFloat = 26
    @ScaledMetric(relativeTo: .title2) private var small: CGFloat = 21

    var body: some View {
        DayRangeView(range: range, format: format, isStacked: true, fontSize: isSmall ? small : large)
    }

    /// Beside the number there is no room for more.
    static let largest = DynamicTypeSize.accessibility1
}

/// Measures high and low at both sizes, before one is chosen.
struct WideRangeRuler: View {
    let range: DayRange?
    let format: WeatherFormat
    @Binding var sizes: WideNumber.RangeSizes

    var body: some View {
        if let range {
            ZStack {
                WideRange(range: range, format: format, isSmall: false)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { sizes.large = $0 }
                WideRange(range: range, format: format, isSmall: true)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { sizes.small = $0 }
            }
            .dynamicTypeSize(...WideRange.largest)
            .hidden()
            .accessibilityHidden(true)
        }
    }
}
