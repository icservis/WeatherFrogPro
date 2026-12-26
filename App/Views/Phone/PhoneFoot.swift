import SwiftUI

/// The buttons over the foot, and the paper that hides the rows behind them.
struct PhoneFoot: View {
    let window: WindowState
    let hasChart: Bool
    let palette: Palette

    var body: some View {
        let paper = Color(palette.paper)
        LinearGradient(
            stops: [
                .init(color: paper.opacity(0), location: 0), .init(color: paper.opacity(0.9), location: 0.26),
                .init(color: paper, location: 0.38),
            ],
            startPoint: .top, endPoint: .bottom)
            .frame(height: 84)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                FloatingCapsule(items: items, palette: palette)
                    .padding(.bottom, 27)
            }
            #if SAMPLE_WEATHER
            .overlay(alignment: .bottom) { SampleLabel().padding(.bottom, 93) }
            #endif
    }

    private var items: [FloatingCapsule.Item] {
        let places = FloatingCapsule.Item(title: Text("Places"), symbol: "list.bullet") { window.page = .places }
        let chart = FloatingCapsule.Item(title: Text("Chart"), symbol: "chart.xyaxis.line") { window.page = .chart }
        let find = FloatingCapsule.Item(title: Text("Find a town"), symbol: "magnifyingglass") {
            window.isFinding = true
        }
        return hasChart ? [places, chart, find] : [places, find]
    }
}
