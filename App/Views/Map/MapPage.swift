import SwiftUI
import WeatherFrogKit

/// A place marked by hand, on a sheet over a phone's page.
struct MapPage: View {
    let services: AppServices
    let window: WindowState
    /// The middle of the map at first.
    let start: Coordinate?
    let palette: Palette
    let isSeen: Bool
    let choose: (Place) -> Void
    let close: () -> Void

    @State private var isTitleCovered = false
    #if SAMPLE_WEATHER
    @Environment(\.dynamicTypeSize) private var typeSize
    #endif

    var body: some View {
        RaisedPage(
            title: Text("Choose on a map"), palette: palette, scrolls: false, hidesTitle: isTitleCovered, close: close
        ) {
            PinMap(
                services: services, window: window, start: start, palette: palette, isSeen: isSeen,
                isOverTitle: $isTitleCovered, choose: choose)
                #if SAMPLE_WEATHER
                // Not over the foot, where the form is. With the largest text the map has no room for it.
                .overlay(alignment: isOnForm ? .bottom : .topLeading) {
                    SampleLabel()
                        .padding(isOnForm ? .bottom : .leading, isOnForm ? 34 : Stage.margin)
                        .padding(.top, isOnForm ? 0 : isTitleCovered ? 38 : 82)
                }
                #endif
        }
    }

    #if SAMPLE_WEATHER
    private var isOnForm: Bool { typeSize.isAccessibilitySize && !isTitleCovered }
    #endif
}
