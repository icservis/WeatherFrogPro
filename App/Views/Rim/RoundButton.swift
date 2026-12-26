import SwiftUI
import WeatherFrogKit

extension EnvironmentValues {
    /// A colour for round buttons in place of glass, which would turn yellow on the orange of a warning.
    @Entry var roundButtonGround: Color?
}

/// The round glass button of 44 points: close, back, settings.
struct RoundButton: View {
    let title: Text
    let symbol: String
    /// Does not grow with the text. A long press shows it large instead.
    var symbolSize: CGFloat = 13
    let palette: Palette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .labelStyle(.iconOnly)
                .font(.system(size: symbolSize, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color(palette.ink))
        .modifier(SkyGlass(palette: palette, shape: .circle))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { label }
        #else
        .help(title)
        #endif
    }

    private var label: some View {
        Label { title } icon: { Image(systemName: symbol) }
    }
}

/// The cross that closes a page. Escape does the same.
struct CloseButton: View {
    let palette: Palette
    let action: () -> Void

    var body: some View {
        RoundButton(
            title: Text("Close", comment: "Spoken for the cross that closes a page."), symbol: "xmark",
            palette: palette, action: action)
            .keyboardShortcut(.cancelAction)
    }
}
