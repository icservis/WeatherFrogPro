import SwiftUI

/// The buttons over the foot, and the paper in which the rows behind them end.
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
        FootPaper(paper: Color(palette.paper))
            // With the paper of the page, when that becomes another.
            .animation(.departs, value: palette)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                FootBar(places: places, chart: chart, find: find, palette: palette)
                    .padding(.bottom, FootStand.margin)
            }
            #if SAMPLE_WEATHER
            .overlay(alignment: .bottom) {
                if hasWeather { SampleLabel().padding(.bottom, 93) }
            }
            #endif
    }

    private var places: FloatingCapsule.Item {
        FloatingCapsule.Item(title: Text("Places"), symbol: "list.bullet") { window.page = .places }
    }

    private var chart: FloatingCapsule.Item {
        FloatingCapsule.Item(title: Text("Chart"), symbol: "chart.xyaxis.line", isEnabled: hasChart) {
            window.page = .chart
        }
    }

    private var find: FloatingCapsule.Item {
        FloatingCapsule.Item(title: Text("Find a town"), symbol: "magnifyingglass") { window.isFinding = true }
    }
}

/// Softly, so that the page goes on under the upper half of the glass, and yet no word stands beside or below the rest.
private struct FootPaper: View {
    let paper: Color

    private static let stops: [(opacity: Double, location: Double)] = [
        (0, 0), (0.06, 0.1), (0.3, 0.22), (0.65, 0.36), (0.92, 0.48), (1, 0.58),
    ]

    var body: some View {
        LinearGradient(
            stops: Self.stops.map { .init(color: paper.opacity($0.opacity), location: $0.location) },
            startPoint: .top, endPoint: .bottom)
            .frame(height: 104)
    }
}
