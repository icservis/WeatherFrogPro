import SwiftUI
import WeatherFrogKit

/// The next 72 hours in the place of the page. Beside the list of a phone on its side they are those that the phone
/// shows alone, at the same hour.
struct WideChart: View {
    let moment: Moment
    let window: WindowState
    /// The page's, with the window's size.
    let stage: WideStage
    let format: WeatherFormat
    let close: () -> Void

    var body: some View {
        if stage.isLow {
            // Without the room that a phone keeps free at the window's beginning.
            let cut = stage.isPushed ? max(0, stage.lead - stage.margin) : 0
            GraphPage(
                placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
                format: format, credit: moment.credit, localTimeNote: moment.localTimeNote, hasClose: false,
                sight: stage.isPushed ? stage.sight + cut : nil,
                rest: window.hourRest(for: moment.place.id), close: close)
                .id(moment.place.id)
                .safeAreaPadding(.leading, stage.lead)
                .safeAreaPadding(.trailing, stage.bar)
                .frame(width: stage.sheetWidth, height: stage.height)
                // A sheet of its own there, as the page beside the list of an iPad.
                .mask {
                    UnevenRoundedRectangle(topLeadingRadius: stage.isPushed ? Stage.corner : 0, style: .circular)
                        .padding(.leading, cut)
                }
                .offset(x: -cut)
                // Or it would take the keys from the search in the list.
                .disabled(stage.isPushed)
        } else {
            GraphPage(
                placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
                format: format, credit: moment.credit, localTimeNote: moment.localTimeNote,
                pinned: GraphPage.askedHour, hasClose: false, wide: stage,
                rest: window.hourRest(for: moment.place.id), close: close)
                // One that still fades would come back with the numbers of the place before.
                .id(moment.place.id)
                .accessibilityAction(.escape, close)
        }
    }
}
