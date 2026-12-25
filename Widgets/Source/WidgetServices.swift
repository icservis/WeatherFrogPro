import CoreLocation
import Foundation
import WeatherFrogKit

/// Where the widget gets its places and its weather. It only ever reads the place book.
enum WidgetServices {
    #if SAMPLE_WEATHER
    static let source = WidgetContent.Source.sample
    #else
    static let source = WidgetContent.Source.service
    #endif

    // The extension's own folders. App and extension do not share one yet.
    private static let support = URL.applicationSupportDirectory.appending(
        path: Bundle.main.bundleIdentifier ?? "WeatherFrogWidgets", directoryHint: .isDirectory)
    private static let forecasts = URL.cachesDirectory.appending(
        path: source == .sample ? "SampleForecasts" : "Forecasts", directoryHint: .isDirectory)
    static let failures = support.appending(
        path: source == .sample ? "SampleFailures.json" : "Failures.json", directoryHint: .notDirectory)

    static let provider: ForecastProvider = {
        #if SAMPLE_WEATHER
        ForecastProvider(source: SampleWeatherSource(), store: ForecastStore(directory: forecasts))
        #else
        ForecastProvider(source: WeatherKitSource(), store: ForecastStore(directory: forecasts))
        #endif
    }()

    /// `nil` when there is a book that cannot be read.
    static func book() -> PlaceBook? {
        #if SAMPLE_WEATHER
        SamplePlaces.book(nil, first: nil)
        #else
        PlaceStore.peek(at: support.appending(path: "Places.json", directoryHint: .notDirectory))
        #endif
    }

    static var format: WeatherFormat { WeatherFormat() }

    /// Where the person is now, for this widget only, when the app has not looked for long. The place as it is in
    /// the book when the system does not let widgets know, and the system's question is never put.
    @MainActor
    static func current(_ place: Place, in book: PlaceBook, at now: Date) async -> Place {
        guard place.id == Place.hereID, book.isHereOld(at: now), CLLocationManager().isAuthorizedForWidgetUpdates,
              let found = try? await DeviceLocation().coordinate(mayAsk: false),
              let coordinate = Coordinate(latitude: found.latitude, longitude: found.longitude)
        else { return place }
        let near = try? await TownList().nearestTown(
            latitude: coordinate.latitude, longitude: coordinate.longitude)
        return Place(kind: .here(near: near), coordinate: coordinate)
    }
}
