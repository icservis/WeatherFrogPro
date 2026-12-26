import SwiftUI
import WeatherFrogKit

/// The next 72 hours in the place of the page.
struct WideChart: View {
    let moment: Moment
    /// The page's, with the window's size.
    let stage: WideStage
    let format: WeatherFormat
    let close: () -> Void

    var body: some View {
        GraphPage(
            placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
            format: format, credit: moment.credit, localTimeNote: moment.localTimeNote,
            pinned: GraphPage.askedHour, hasClose: false, wide: stage, close: close)
            .accessibilityAction(.escape, close)
    }
}
