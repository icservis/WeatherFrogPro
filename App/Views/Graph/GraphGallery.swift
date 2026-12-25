import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the chart of one mood instead of this view when the app is started with `-showGraph YES`, at
    /// the mood's own moment and town: `-sampleMood rain`, else `sun`.
    ///
    /// Further arguments: `-graphHour 30` to read that hour, `-graphNote YES` for the note about the times,
    /// `-graphEmpty YES` for weather that has expired, `-graphSize 693x320` for a window of that
    /// size. Only builds with sample weather have it.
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

#if SAMPLE_WEATHER

private struct GraphGallery: View {
    private let mood = SamplePlaces.mood ?? .sun
    private let hour = UserDefaults.standard.object(forKey: "graphHour") == nil
        ? nil : UserDefaults.standard.integer(forKey: "graphHour")
    private let hasNote = UserDefaults.standard.bool(forKey: "graphNote")
    private let isEmpty = UserDefaults.standard.bool(forKey: "graphEmpty")
    private let size = UserDefaults.standard.string(forKey: "graphSize")?.split(separator: "x")
        .compactMap { Double($0) } ?? []
    @State private var isClosed = false
    @Environment(\.weatherFormat) private var format

    var body: some View {
        if isClosed {
            Button { isClosed = false } label: { Text(verbatim: "Show again") }
        } else if let town = SamplePlaces.town(mood.townKey), let place = town.coordinate,
                  let zone = TimeZone(identifier: town.timeZoneIdentifier) {
            GraphPage(
                placeName: town.name(in: format.locale.language),
                forecast: .sample(mood, at: place, date: mood.moment, timeZone: zone), timeZone: zone,
                now: isEmpty ? mood.moment.addingTimeInterval(86400) : mood.moment, format: format, credit: .sample,
                localTimeNote: hasNote ? "Shown in local time" : nil, pinned: hour
            ) { isClosed = true }
            .frame(width: size.first.map { CGFloat($0) }, height: size.last.map { CGFloat($0) })
            #if os(macOS)
            // Takes the picture when started with `-snapshot YES`.
            .modifier(AttentionObserver { _, _ in })
            #endif
        }
    }
}
#endif
