import Foundation
import WeatherFrogKit

extension AppServices {
    /// The services of this build: sample weather or WeatherKit, never one instead of the other.
    static func standard() -> AppServices {
        let support = URL.applicationSupportDirectory.appending(
            path: Bundle.main.bundleIdentifier ?? "WeatherFrog", directoryHint: .isDirectory)
        #if SAMPLE_WEATHER
        // Launch arguments for testing, such as `-sampleFailure offline -place oslo`.
        let arguments = UserDefaults.standard
        let failure: ForecastError? = switch arguments.string(forKey: "sampleFailure") {
        case "offline": .offline
        case "notPermitted": .notPermitted(detail: "sample: not permitted")
        case "unavailable": .unavailable(detail: "sample: unavailable")
        default: nil
        }
        let lifetime = arguments.double(forKey: "sampleLifetime")
        let source = SampleWeatherSource(
            failure: failure,
            // A past `-sampleNow` would otherwise make everything expired on arrival.
            lifetime: (lifetime > 0 ? lifetime : 60 * 60) + max(0, -AppClock.offset),
            delay: arguments.double(forKey: "sampleDelay"), now: { AppClock.now })
        // Folders and files of their own, so that a WeatherKit build never reads made-up things as real.
        // Emptied at launch, so that the arguments above always take effect.
        let directory = URL.cachesDirectory.appending(path: "SampleForecasts", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: directory)
        let file = support.appending(path: "SamplePlaces.json", directoryHint: .notDirectory)
        try? FileManager.default.removeItem(at: file)
        let book = SamplePlaces.book(
            arguments.string(forKey: "samplePlaces"), first: arguments.string(forKey: "place"))
        let credit = CreditModel.Credit.none
        #else
        let source = WeatherKitSource()
        let directory = URL.cachesDirectory.appending(path: "Forecasts", directoryHint: .isDirectory)
        let file = support.appending(path: "Places.json", directoryHint: .notDirectory)
        let book: PlaceBook? = nil
        let credit = CreditModel.Credit.unavailable
        #endif
        let provider = ForecastProvider(source: source, store: ForecastStore(directory: directory))
        let places = PlacesModel(store: PlaceStore(file: file), sample: book)
        let services = AppServices(provider: provider, places: places, credit: credit)
        #if SAMPLE_WEATHER
        if arguments.string(forKey: "place") != nil || arguments.string(forKey: "samplePlaces") != nil {
            services.launchPlaceID = places.fallback?.id
        }
        if arguments.string(forKey: "place") == "here" { services.launchPlaceID = Place.hereID }
        #endif
        return services
    }
}
