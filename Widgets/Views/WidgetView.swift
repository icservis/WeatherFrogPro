import SwiftUI
import WeatherFrogKit
import WidgetKit

/// A widget without its ground, drawn from its size alone.
struct WidgetView: View {
    let content: WidgetContent
    let family: WidgetLine.Family

    var body: some View {
        WidgetReader(content: content, family: family) { plan, look in
            WidgetDrawing(content: content, plan: plan, look: look)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: content.spoken))
        }
    }
}

/// The sky behind a widget. Apart from the rest, because the system takes it away in some places.
struct WidgetGround: View {
    let content: WidgetContent
    let family: WidgetLine.Family

    var body: some View {
        WidgetReader(content: content, family: family) { plan, look in
            if look.style == .full, family != .rectangular {
                let isSunny = content.state == .noPlace || content.weather?.scenery.backdrop == .sun
                let horizon = isSunny && !look.palette.isDark ? plan.sunnyHorizon : plan.horizon
                SkyView(fields: look.palette.sky, ratio: plan.size.height / max(1, horizon))
                    .overlay {
                        if let scenery = content.weather?.scenery {
                            StillFallingView(scenery: scenery, horizon: horizon, words: plan.words)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Makes the plan and the colours from the size and the style the system asks for.
private struct WidgetReader<Drawing: View>: View {
    let content: WidgetContent
    let family: WidgetLine.Family
    @ViewBuilder let drawing: (WidgetPlan, WidgetLook) -> Drawing

    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.widgetHasGround) private var hasGround
    @Environment(\.widgetAccent) private var accent
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { space in
            let style: WidgetLook.Style = mode != .fullColor ? .oneColour : hasGround ? .full : .dark
            let look = WidgetLook(
                content, style: style, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased,
                accent: accent)
            let request = WidgetPlan.Request(
                content: content, size: space.size, isFlat: look.isFlat, typeSize: typeSize)
            drawing(WidgetPlan(for: family, request), look)
        }
        // Numbers and hours run from left to right in every language of the app.
        .environment(\.layoutDirection, .leftToRight)
    }
}
