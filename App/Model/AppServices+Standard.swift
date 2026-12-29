import Foundation
import WeatherFrogKit

extension AppServices {
    /// The services of this build: sample weather or WeatherKit, never one instead of the other.
    static func standard() -> AppServices {
        let support = URL.applicationSupportDirectory.appending(
            path: Bundle.main.bundleIdentifier ?? "WeatherFrog", directoryHint: .isDirectory)
        let shared = SharedGroup.folder
        #if SAMPLE_WEATHER
        // Launch arguments for testing, such as `-sampleFailure offline -place oslo`.
        // -place prague|oslo|longyearbyen|sydney|seville|brno|reykjavik|tokyo|here: the opened place.
        // -samplePlaces none|many|moods|twenty: another list; `moods` has a different mood in each place.
        // -sampleMood sun|heat|clearNight|rain|cloud|fog|frost|frostDay|severe|midnightSun|dryWeek|missingHours|
        //   faintDrizzle: the opened place's weather; without -place it opens the mood's own town. With -place here it
        //   is the weather of every place that -samplePlaces moods does not list.
        // -sampleNow 2026-12-25T07:30:00Z: the clock, else the moment of the mood or of the list of moods.
        // -sampleWarnings 1|2|3: so many short official warnings in every place.
        // -sampleFailure offline|notPermitted|unavailable, -sampleLifetime and -sampleDelay in seconds.
        // -sampleFailureAfter 1: so many answers come before the failure.
        // -sampleCurrentLifetime 5: only the current weather runs out so soon, and the hours stand in for it.
        // -sampleRoadFailure offline|noRoad|tooMany|unavailable, -sampleRoadDelay in seconds: the same for a road.
        // -showRoad YES -roadTo brno opens the page with it, see `RoadAsked`.
        let arguments = UserDefaults.standard
        let failure: ForecastError? = switch arguments.string(forKey: "sampleFailure") {
        case "offline": .offline
        case "notPermitted": .notPermitted(detail: "sample: not permitted")
        case "unavailable": .unavailable(detail: "sample: unavailable")
        default: nil
        }
        let roadFailure: RoadError? = switch arguments.string(forKey: "sampleRoadFailure") {
        case "offline": .offline
        case "noRoad": .noRoad
        case "tooMany": .tooMany
        case "unavailable": .unavailable(detail: "sample: unavailable")
        default: nil
        }
        let roads = SampleRoadSource(failure: roadFailure, delay: arguments.double(forKey: "sampleRoadDelay"))
        let lifetime = arguments.double(forKey: "sampleLifetime")
        let currentLifetime = arguments.double(forKey: "sampleCurrentLifetime")
        let opened = openedPlaceKey
        let answers = arguments.integer(forKey: "sampleFailureAfter")
        let sample = SampleWeatherSource(
            failure: answers > 0 ? nil : failure,
            // A past `-sampleNow` would otherwise make everything expired on arrival.
            lifetime: (lifetime > 0 ? lifetime : 60 * 60) + max(0, -AppClock.offset),
            delay: arguments.double(forKey: "sampleDelay"),
            moods: SamplePlaces.spots(arguments.string(forKey: "samplePlaces"), opened: opened),
            // Where the person is cannot be listed beforehand, so every unlisted place gets the mood.
            everywhere: opened == "here" ? SamplePlaces.mood : nil, now: { AppClock.now })
        let failing = FailingLater(
            source: SampleWarnings(source: sample, count: arguments.integer(forKey: "sampleWarnings")),
            answers: answers > 0 ? answers : .max, failure: failure,
            currentLifetime: currentLifetime)
        let source = SkyHandSource(source: SampleRoadWeather(source: failing, roads: roads))
        // Folders and files of their own, so that a WeatherKit build never reads made-up things as real.
        // Emptied at launch, so that the arguments above always take effect. The weather of widgets neither fails nor
        // runs out so soon, and in a common folder it would stand in for the app's.
        let common = failure == nil && lifetime <= 0 && currentLifetime <= 0 ? shared : nil
        let directory = common?.forecasts("SampleForecasts")
            ?? URL.cachesDirectory.appending(path: "SampleForecasts", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: directory)
        // The widgets go on with old hours, which the app must not wipe from the folder of both.
        let store = ForecastStore(directory: directory, keep: common == nil ? 0 : WidgetTimeline.carry)
        let credit = CreditModel.Credit.sample
        #else
        let source = WeatherKitSource()
        let roads = MapRoadSource()
        let own = URL.cachesDirectory.appending(path: "Forecasts", directoryHint: .isDirectory)
        // The widgets go on with old hours, which the app must not wipe from the folder of both.
        let store = shared?.forecasts("Forecasts")
            .map { ForecastStore(directory: $0, former: own, keep: WidgetTimeline.carry) }
            ?? ForecastStore(directory: own)
        let credit = CreditModel.Credit.unavailable
        #endif
        let book = sampleBook()
        let ownFile = support.appending(
            path: book == nil ? "Places.json" : "SamplePlaces.json", directoryHint: .notDirectory)
        let file: URL
        if book == nil {
            file = shared?.takeOver(ownFile) ?? ownFile
        } else {
            file = shared?.file("SamplePlaces.json") ?? ownFile
            // The shared one is written over instead: without a file a widget would say that there is no place.
            if shared == nil { try? FileManager.default.removeItem(at: file) }
        }
        // Asked for in any case, as it brings the units along. While the book could not be copied the widgets do not
        // see what the app has, and what they were told now would be no news to the launch that copies it.
        let teller = WidgetTeller.standard()
        let widgets = file == ownFile ? nil : teller
        let provider = ForecastProvider(source: source, store: store, onNew: { place in
            // Widgets that ask for themselves have no use for the app's forecasts.
            guard SharedFolder.sharesForecasts, let widgets else { return }
            Task { @MainActor in widgets.hearForecast(at: place) }
        })
        let places = PlacesModel(store: PlaceStore(file: file), sample: book)
        let services = AppServices(
            provider: provider, source: source, roads: roads, places: places, credit: credit, widgets: widgets)
        #if DEBUG
        if hasPlaceArguments { services.launchPlaceID = places.fallback?.id }
        if UserDefaults.standard.string(forKey: "place") == "here" { services.launchPlaceID = Place.hereID }
        #endif
        return services
    }

    /// Test places in place of a person's own list, which stays untouched. Sample weather always has
    /// them, real weather only when a launch argument asks.
    private static func sampleBook() -> PlaceBook? {
        #if DEBUG
        #if !SAMPLE_WEATHER
        guard hasPlaceArguments else { return nil }
        #endif
        let arguments = UserDefaults.standard
        return SamplePlaces.book(arguments.string(forKey: "samplePlaces"), first: openedPlaceKey)
        #else
        return nil
        #endif
    }

    #if DEBUG
    private static var hasPlaceArguments: Bool {
        #if SAMPLE_WEATHER
        let keys = ["place", "samplePlaces", "sampleMood"]
        #else
        let keys = ["place", "samplePlaces"]
        #endif
        return keys.contains { UserDefaults.standard.string(forKey: $0) != nil }
    }

    /// The place to open: `-place`, or else the town of `-sampleMood`.
    private static var openedPlaceKey: String? {
        let place = UserDefaults.standard.string(forKey: "place")
        #if SAMPLE_WEATHER
        return place ?? SamplePlaces.mood?.townKey
        #else
        return place
        #endif
    }
    #endif
}

#if SAMPLE_WEATHER
/// Answers a few times, and then no more. What is current may run out before the rest.
private actor FailingLater: WeatherSource {
    private let source: SampleWarnings
    private var answers: Int
    private let failure: ForecastError?
    /// 0 is that of the rest.
    private let currentLifetime: TimeInterval

    init(source: SampleWarnings, answers: Int, failure: ForecastError?, currentLifetime: TimeInterval) {
        self.source = source
        self.answers = answers
        self.failure = failure
        self.currentLifetime = currentLifetime
    }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        if answers <= 0, let failure { throw failure }
        answers -= 1
        let forecast = try await source.forecast(at: place)
        guard currentLifetime > 0, let current = forecast.current else { return forecast }
        // With the clock put back it would else have run out on arrival, as above.
        let expires = max(AppClock.now, .now).addingTimeInterval(currentLifetime)
        return Forecast(
            place: forecast.place, fetchedAt: forecast.fetchedAt, current: Expiring(current.value, expires: expires),
            hours: forecast.hours, days: forecast.days, warnings: forecast.warnings)
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { try await source.credit() }
}
#endif
