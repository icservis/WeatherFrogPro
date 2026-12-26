import SwiftUI
import WeatherFrogKit

/// The chart, which comes over the page of a wide window.
struct ChartOverPage: ViewModifier {
    let moment: Moment?
    let window: WindowState

    @Environment(\.weatherFormat) private var format

    func body(content: Content) -> some View {
        let isShown = Binding {
            window.page == .chart && moment != nil
        } set: { isShown in
            if !isShown, window.page == .chart { window.page = .today }
        }
        #if os(iOS)
        content.fullScreenCover(isPresented: isShown) { chart }
        #else
        content.sheet(isPresented: isShown) { chart }
        #endif
    }

    private var chart: some View {
        moment.map { moment in
            GraphPage(
                placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
                format: format, credit: moment.credit, localTimeNote: moment.localTimeNote
            ) { window.page = .today }
        }
        #if os(macOS)
        .frame(minWidth: 340, idealWidth: 760, minHeight: 380, idealHeight: 440)
        #endif
        .modifier(OwnAppearance(isPresented: true))
    }
}
