import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the chart of one mood instead of this view when the app is started with `-showGraph YES`, at
    /// the mood's own moment and town: `-sampleMood rain`, else `sun`.
    ///
    /// Further arguments: `-graphHour 30` to read that hour, `-graphNote YES` for the note about the times,
    /// `-graphEmpty YES` for weather that has expired, `-graphSize 693x320` for a window of that
    /// size, a phone's with what its housing and its home bar take. `-graphWide ipad`, `mac` or `duo` puts it in the
    /// place of a wide page, and `-graphText accessibility3` gives a size of the text, which a Mac does not have.
    /// Only builds with sample weather have it.
    @ViewBuilder func graphGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showGraph") {
            GraphGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

extension GraphPage {
    /// The hour asked for with `-graphHour`, also where the chart stands in the page of the app.
    static var askedHour: Int? {
        #if SAMPLE_WEATHER
        UserDefaults.standard.object(forKey: "graphHour") == nil
            ? nil : UserDefaults.standard.integer(forKey: "graphHour")
        #else
        nil
        #endif
    }
}

#if SAMPLE_WEATHER

private struct GraphGallery: View {
    private let mood = SamplePlaces.mood ?? .sun
    private let hasNote = UserDefaults.standard.bool(forKey: "graphNote")
    private let isEmpty = UserDefaults.standard.bool(forKey: "graphEmpty")
    private let size = UserDefaults.standard.string(forKey: "graphSize")?.split(separator: "x")
        .compactMap { Double($0) } ?? []
    private let wide = UserDefaults.standard.string(forKey: "graphWide")
    private let text = DynamicTypeSize.allCases
        .first { "\($0)" == UserDefaults.standard.string(forKey: "graphText") } ?? .large
    @State private var isClosed = false
    @Environment(\.weatherFormat) private var format

    var body: some View {
        if isClosed {
            Button { isClosed = false } label: { Text(verbatim: "Show again") }
        } else if let town = SamplePlaces.town(mood.townKey), let place = town.coordinate,
                  let zone = TimeZone(identifier: town.timeZoneIdentifier) {
            let made = Forecast.sample(mood, at: place, date: mood.moment, timeZone: zone)
            GraphPage(
                placeName: town.name(in: format.locale.language),
                forecast: SkyHand.asked?.applied(to: made) ?? made, timeZone: zone,
                now: isEmpty ? mood.moment.addingTimeInterval(86400) : mood.moment, format: format, credit: .sample,
                localTimeNote: hasNote ? "Shown in local time" : nil, pinned: GraphPage.askedHour,
                hasClose: window == nil, wide: window
            ) { isClosed = true }
            .modifier(WindowOfSize(size: size))
            .dynamicTypeSize(text)
            .modifier(OwnAppearance())
            #if os(macOS)
            // Takes the picture when started with `-snapshot YES`.
            .modifier(AttentionObserver { _, _ in })
            #endif
        }
    }
}

extension GraphGallery {
    private var window: WideStage? {
        guard let wide, size.count == 2 else { return nil }
        return WideStage(
            size: CGSize(width: size[0], height: size[1]), hasPlacesOpen: false, isMac: wide == "mac",
            bar: wide == "duo" ? 84 : 0, hasLargeText: text.isAccessibilitySize)
    }
}

/// Stands for another window than the app's own.
private struct WindowOfSize: ViewModifier {
    /// Width and height, or nothing for the window there is.
    let size: [Double]

    func body(content: Content) -> some View {
        if size.count == 2 {
            let (width, height) = (CGFloat(size[0]), CGFloat(size[1]))
            content
                .safeAreaPadding(insets(width, height))
                .frame(width: width, height: height)
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .ignoresSafeArea()
        } else {
            content
        }
    }

    private func insets(_ width: CGFloat, _ height: CGFloat) -> EdgeInsets {
        // A closed iPhone Duo has its camera and its clock at one side.
        if (width, height) == (466, 678) { return EdgeInsets(top: 0, leading: 0, bottom: 21, trailing: 84) }
        if (width, height) == (678, 466) { return EdgeInsets(top: 0, leading: 84, bottom: 21, trailing: 0) }
        // A phone without a home button.
        guard min(width, height) < 480, max(width, height) >= 740 else { return EdgeInsets() }
        return width > height
            ? EdgeInsets(top: 0, leading: 62, bottom: 21, trailing: 62)
            : EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
    }
}
#endif
