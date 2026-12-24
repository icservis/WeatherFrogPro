import Foundation
import WeatherFrogKit

extension WeatherModel {
    /// The model of this build: sample weather or WeatherKit, never one instead of the other.
    static func standard() -> WeatherModel {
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
        let source = SampleWeatherSource(failure: failure, lifetime: lifetime > 0 ? lifetime : 60 * 60)
        let place = arguments.string(forKey: "place").flatMap(Place.init(rawValue:)) ?? .prague
        // A folder of its own, so that a WeatherKit build never reads made-up weather as real.
        // Emptied at launch, so that the arguments above always take effect.
        let directory = URL.cachesDirectory.appending(path: "SampleForecasts", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: directory)
        let credit = Credit.none
        #else
        let source = WeatherKitSource()
        let place = Place.prague
        let directory = URL.cachesDirectory.appending(path: "Forecasts", directoryHint: .isDirectory)
        let credit = Credit.unavailable
        #endif
        let provider = ForecastProvider(source: source, store: ForecastStore(directory: directory))
        return WeatherModel(provider: provider, place: place, credit: credit)
    }
}
