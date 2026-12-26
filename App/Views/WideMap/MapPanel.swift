import SwiftUI
import WeatherFrogKit

extension MapForm {
    /// The rows in a wide window, beside each other. Tab goes through them as they are read.
    func panel(_ map: WideMapStage) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                words
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: map.wordsWidth, alignment: .leading)
                Spacer(minLength: 0)
                Button(action: markMiddle) { Label("Use the middle of the map", systemImage: "scope") }
                    .buttonStyle(PanelButtonStyle(palette: palette))
                    .fixedSize()
            }
            .frame(height: 44)
            .padding(.top, 12)
            HStack(spacing: 16) {
                field.frame(width: map.fieldWidth)
                // Both of one size, where they are too long.
                OneTextSize {
                    HStack(spacing: 16) {
                        pin { PinLabel(isPinned: isKept) }
                            .buttonStyle(PanelButtonStyle(palette: palette))
                        showWeather { Text("Show weather") }
                            .buttonStyle(PanelButtonStyle(palette: palette, isFilled: true))
                    }
                    .fixedSize()
                }
                .frame(width: map.buttonsWidth, alignment: .trailing)
                // Not while a town is looked up, which would flicker.
                .disabled(model.marked == nil)
            }
            .frame(height: 44)
            .padding(.top, 10)
            HStack(spacing: 24) {
                WeatherCreditView(credit: credit, isCompact: true, palette: palette, font: .wide(.footnote))
                    .fixedSize()
                Spacer(minLength: 0)
                #if SAMPLE_WEATHER
                SampleLabel(font: .wide(.footnote)).fixedSize()
                #endif
            }
            .frame(height: 44)
            .padding(.top, 20)
            Spacer(minLength: 0)
        }
        .frame(width: map.inner, height: map.panelHeight)
        .padding(.leading, map.stage.margin)
        .frame(width: map.stage.sheetWidth, alignment: .leading)
    }
}

/// A button of the panel, 44 high: words beside a blue symbol, or filled on `well`.
private struct PanelButtonStyle: ButtonStyle {
    let palette: Palette
    var isFilled = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(PanelLabelStyle(symbol: palette.blue))
            .wideText(.body, weight: isFilled ? .semibold : .medium)
            .lineLimit(1)
            .foregroundStyle(Color(palette.ink))
            .padding(.horizontal, isFilled ? 22 : 0)
            .frame(minWidth: 44, minHeight: 44)
            .background { if isFilled { Color.clear.modifier(Well(corner: 22, palette: palette)) } }
            .contentShape(.rect(cornerRadius: isFilled ? 22 : 0))
            .opacity(isEnabled ? configuration.isPressed ? 0.5 : 1 : 0.5)
    }
}

private struct PanelLabelStyle: LabelStyle {
    let symbol: LinearColor

    @ScaledMetric(relativeTo: .body) private var width = 20

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .imageScale(.small)
                .foregroundStyle(Color(symbol))
                .frame(minWidth: width)
            configuration.title
        }
    }
}
