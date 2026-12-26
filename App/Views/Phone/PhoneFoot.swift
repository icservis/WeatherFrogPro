import SwiftUI

/// The buttons over the foot, and the paper that hides the rows behind them.
struct PhoneFoot: View {
    let window: WindowState
    /// Something of the weather is on the page.
    let hasWeather: Bool
    let hasChart: Bool
    /// That of the weather, or of a page that has none.
    let palette: Palette

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        // A new page still stands in the colours of the one before it for a moment.
        let palette = window.pageSky?
            .palette(isDark: palette.isDark, hasIncreasedContrast: contrast == .increased) ?? palette
        let paper = Color(palette.paper)
        LinearGradient(
            stops: [
                .init(color: paper.opacity(0), location: 0), .init(color: paper.opacity(0.9), location: 0.26),
                .init(color: paper, location: 0.38),
            ],
            startPoint: .top, endPoint: .bottom)
            // With the paper of the page, when that becomes another.
            .animation(.departs, value: palette)
            .frame(height: 84)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                FloatingCapsule(items: items, palette: palette)
                    .padding(.bottom, 27)
            }
            #if SAMPLE_WEATHER
            .overlay(alignment: .bottom) {
                if hasWeather { SampleLabel().padding(.bottom, 93) }
            }
            #endif
    }

    private var items: [FloatingCapsule.Item] {
        let places = FloatingCapsule.Item(title: Text("Places"), symbol: "list.bullet") { window.page = .places }
        let chart = FloatingCapsule.Item(title: Text("Chart"), symbol: "chart.xyaxis.line", isEnabled: hasChart) {
            window.page = .chart
        }
        let find = FloatingCapsule.Item(title: Text("Find a town"), symbol: "magnifyingglass") {
            window.isFinding = true
        }
        return [places, chart, find]
    }
}
