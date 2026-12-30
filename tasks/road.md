# Weather on the road: the parts under the page

Phase 7 of `todo.md`. Nothing here draws. The page is built later on top of it, after the owner has seen the drawing.

What the page will do, so that the parts fit: one enters a destination (start: my location or a place), an Apple map shows the road
in the colours of its weather with a sign per stop (symbol, degrees, time). A sheet reads ONE stop: number, time,
condition, town. Pulled up, it shows a line of temperature along the road; a finger on it goes from stop to stop, and the dot on the
map goes along. A slider and a day choose when one leaves, and everything follows at once without asking the network again.

## Rules
- Every number shown is one that the service gave for a stop and an hour. Nothing is blended between two stops: across a mountain that would be
  wrong, and Apple asks for a notice where its data were changed. The line between the stops is only a drawing. So the big number,
  the sign on the map and the point of the line always agree.
- Apple's agreement: road, length and times are Map Data. In memory only, never written to disk, never in the shared folder, never in a
  widget or an alert, never in the log. So `Road`, `RoadPoint`, `RoadStop`, `RoadTrip` and `RoadReading` are NOT `Codable`, unlike the other
  models, and a `RoadError` holds a domain and a code, never a coordinate. No real answer of MapKit or WeatherKit in the repository, also not in tests or samples: not even a shortened one.
- One place asked of WeatherKit is one call of a monthly quota: at most 12 stops, ask 3 at a time at most, keep each until it expires.
- Nothing expired is shown. Official warnings word for word, with agency and link. Times are estimates.
- No sentence may promise safety. Not "safe", "good to drive", "dangerous".
- The package knows neither MapKit nor SwiftUI. Swift 6, strict concurrency, lines up to 120 characters, comments say why.
  English and Czech for every text (`Wording`, `ClockTime`, see `OutlookText.swift`), the text catalogues are not re-sorted.
- iOS 18 and macOS 15 are the oldest systems. `MKMapItem(location:address:)` is from 26 on, `init(placemark:)` before.

## A. Package, new folder `Road/`
1. `Road`: a road as a map service found it. `points` (latitude, longitude as they came, share of the length 0...1, not falling),
   `length` in m, `duration` in s. Failable `init(track:length:duration:)` (at least two points, finite, > 0). `point(at share)`
   between two points. Share by true distance on the ground.
2. `RoadStop`: see the signatures. `coordinate` is the point ON the road (the weather of the road, not of the town centre).
   `Road.stops(...)` async: number of parts = duration / 55 min rounded, at least 1 (under 40 min) else 2, at most 11.
   Between the ends: for each middle stop look in a window of half a part to both sides of its even place (+-32 % left big towns out), a third of a part from the next stop at least, take the town that is largest
   for its distance (population / (4 km + distance), within 12 km of the road, whole towns only), the stop stands where the road is
   nearest to it; no town: stop at the even place, named after `nearestTown` within 30 km (its time zone within 150 km). No town twice, and none that is the start or the end. Order of shares kept. The ends
   are named by the app, after what the person chose.
   `TownList` gets ONE new query for this. Sampling the road: enough points, not all 11,000. Measure: a road of 1,000 km in under 0.3 s.
3. `RoadTrip`: road, stops, `leaving: Date`. `arrival(at share)` = leaving + share * duration. Changing `leaving` is cheap and asks
   nothing. `latestLeaving(...)`: so that one still arrives within the hours of the forecast. Rounding to 5 minutes only in the text.
4. `RoadReading`: one stop at the moment one is there: the hour of its forecast that holds that moment, unchanged, a `RoadHazard`, and the
   `SkyWeather` for the picture. None for a stop without weather, with expired hours, or with hours that do not reach.
   `RoadHazard`: one kind per stop for the colour of the road, which changes halfway between two stops. Take the thresholds and words
   that the app already has (`AlertRules`, `HourSign`, `WetSpell`), do not invent new ones where there is one. Name in the report those you had to invent.
5. `RoadSummary`, from the stops only, a stretch reaching halfway to the next stop, with text: one short sentence for the whole drive in the language of the format's locale.
   "Dry all the way." / "Snow, 08:40 to 09:25." / "Fog, snow and rain, 08:35 to 11:20." / with a dry gap of 40 minutes or more two parts, each with its two worst kinds (only one until 2026-12-30, so that rain before snow was told as snow; the owner chose "Name both"):
   "Fog, 08:30 to 09:15, and rain and snow, 10:10 to 12:55." The same kinds in both parts are named once. At most two parts, in the order of the road: of more, the two neighbours with the shortest dry gap become one until two are left, never across a stop without weather; if more than two are left then, the two worst are told. Times of the clock at the place, rounded to 5 min; where the clocks go back on the way the earlier one goes on, and a time a day or more after the one before names its day.
   When a stop has no weather, say nothing about it and do not claim "all the way"; if nothing bad is known then, there is no sentence at all. Good Czech, not word for word.
6. `RoadWeather` (actor): asks a `WeatherSource` for stops, 3 at a time, tells each as it comes (AsyncStream or callback). First what
   the app already has unexpired (`known: @Sendable (Coordinate) async -> Forecast?`), then its own memory until the hours expire. When only the warnings have expired (after 5 minutes) it asks again, and the hours stay the answer if that fails. A question ends after 45 seconds. Failures: that stop alone is
   missing; offline or notPermitted stops the rest at once; a pause of a minute after a refusal, unless a person asks again. Never touches `ForecastStore` or the pause of
   `ForecastProvider`. Cancelling stops asking. The same coordinate is never asked twice at once.
7. `RoadSource` protocol: `road(from:to:leaving:) async throws(RoadError) -> Road`. `RoadError`: offline, noRoad, tooMany, cancelled, unavailable(detail).
8. Tests (Swift Testing) for all of it, with roads and hours made by hand: share and arrival; date line; a road of 1 km, of 40 min, of 10 h; a stop in
   another time zone; leaving before midnight, the night on the way; daylight saving; hours that end on the way; one stop missing; every sentence in both
   languages; the 3 at a time; cancelling; expiry; no second question when only the time of leaving changes.

### Signatures, fixed (more may be added, these keep their meaning)
```swift
public struct RoadPoint: Sendable, Hashable { public let latitude, longitude, share: Double }
public struct Road: Sendable, Hashable {
    public let points: [RoadPoint]; public let length: Double; public let duration: TimeInterval
    public init?(track: [(latitude: Double, longitude: Double)], length: Double, duration: TimeInterval)
    public func point(at share: Double) -> RoadPoint
    public func stops(startZone: TimeZone, endZone: TimeZone, towns: TownList?) async -> [RoadStop]
}
public struct RoadStop: Sendable, Hashable, Identifiable {
    public enum Name: Sendable, Hashable { case start, end, town(Town), unnamed }
    public let id: Int; public let name: Name; public let share: Double
    public let coordinate: Coordinate; public let timeZone: TimeZone
}
public struct RoadTrip: Sendable, Hashable {
    public let road: Road; public let stops: [RoadStop]; public var leaving: Date
    public func arrival(at share: Double) -> Date
    public func readings(_ forecasts: [RoadStop.ID: Forecast], at now: Date) -> [RoadReading]
    /// The warnings of all stops, each once, with the stops it was given for.
    public func warnings(_ forecasts: [RoadStop.ID: Forecast], at now: Date) -> [RoadWarning]
}
public enum RoadHazard: Sendable, Hashable, CaseIterable { case dry, fog, rain, snow, ice, storm }
public struct RoadReading: Sendable, Hashable, Identifiable {
    public let stop: RoadStop; public let date: Date; public let hour: HourForecast; public let hazard: RoadHazard
}
public struct RoadSummary { public init?(trip: RoadTrip, readings: [RoadReading]); public func text(_ format: WeatherFormat) -> String }
public enum RoadError: Error, Sendable, Hashable { case offline, noRoad, tooMany, cancelled, unavailable(detail: String) }
public protocol RoadSource: Sendable {
    func road(from: Coordinate, to: Coordinate, leaving: Date) async throws(RoadError) -> Road
}
public actor RoadWeather {
    public struct Answer: Sendable { public let stop: RoadStop.ID; public let result: Result<Forecast, ForecastError> }
    public init(source: any WeatherSource, known: @escaping @Sendable (Coordinate) async -> Forecast?, now: @escaping @Sendable () -> Date)
    public func answers(for stops: [RoadStop], askingNow: Bool) -> AsyncStream<Answer>
}
```

## B. App, new folder `App/Model/Road/` (no views)
1. `MapRoadSource`: MapKit `MKDirections`, car, one road. Maps every error to `RoadError` (`directionsNotFound`, `loadingThrottled`, network, cancelled).
2. `SampleRoadSource` (`#if SAMPLE_WEATHER`): roads drawn by hand between towns of the list (soft bends by arithmetic, no answer of Apple), length and time
   from the distance. Launch arguments beside the others in `AppServices+Standard.swift`: `-sampleRoadFailure offline|noRoad|tooMany|unavailable`, `-sampleRoadDelay`.
   Different weather along the way for pictures: fog, snow, rain, partly cloudy, clear (`SampleMood` has moods; coordinates on the road get one by order).
3. `RoadDrive`, `RoadEnd` and `RoadSearch` (written already, `RoadDrive.swift`): everything the page tells, as one plain value. The page is drawn from it alone, so it can be built and tested without the model.
   `RoadSummary` and `RoadWarning` are `Sendable, Hashable` for it. Warnings that have run out are asked for again at once while the page is in front, where there was one (no stop twice within a minute), and at the other stops when a person comes back to the page. A page that is only visible behind another window asks for them every half an hour at most, as Today does, and until then their row goes. A stop that failed is tried again when a person comes back, and each minute while only the network is missing: its failure stays on screen meanwhile. `isRenewingWarnings` is true while an answer that may bring them back is awaited, so that the page can keep their row; it ends with a failure, and the later tries do not set it again. Expired weather is never `known`: it is `onItsWay` while it is asked for again, else `failed`.
   `RoadModel` makes it. Signatures, fixed:
```swift
@MainActor @Observable final class RoadModel {
    var from: RoadEnd?        // .here at first
    var to: RoadEnd?          // both set: the road is looked for by itself. The ends of the drive that is there already: nothing is asked
    private(set) var search: RoadSearch   // in RoadDrive.swift
    private(set) var drive: RoadDrive?   // stays while other ends are chosen, until another road has been found
    var attention: Attention  // how closely somebody looks at the page. Hidden, nothing that expires is asked for again
    func findAgain()          // "Try again" after `noLocation` and `failed`. A person asked, so no pause
    func askAgain()           // the same for the stops without weather
    func read(_ stop: RoadStop.ID)
    func leave(at date: Date) // held within `drive.leaving`, asks nothing
    func goBack()             // other ends were chosen and given up: those of `drive` again, whatever is under way ends
    func end()                // the page closes: nothing goes on and the road is gone
}
```
   `drive.read` starts at the first stop that is not dry, once all have answered, else at the start, until a person picks one. Only the newest question counts, an older one is cancelled. Another time of leaving asks nothing. Leaving in
   the past moves on to now. Made by `AppServices.makeRoadModel()`.
4. `AppServices` holds only the provider today. `RoadWeather` needs the SAME source as the provider, in sample builds the whole wrapped chain, or
   `-sampleFailure` and `-sampleWarnings` never reach the road. The full forecast is asked for: it is one call either way, and the warnings come with it.
5. App tests for the model with fakes. `project.yml` only if a new folder is not taken by itself.
