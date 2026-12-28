import Foundation
import Testing
import WeatherFrogKit

/// The forecasts fetched for the list are of use to the alerts too.
@MainActor
struct PlaceListForecastTests {
    @Test func everyFetchedForecastIsHandedOn() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "list-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let provider = ForecastProvider(source: PlainSource(), store: ForecastStore(directory: directory))
        let place = Place(
            kind: .here(near: nil), coordinate: try #require(Coordinate(latitude: 50.09, longitude: 14.42)))
        var book = PlaceBook()
        book.locate(place, at: .now)
        let list = PlaceListWeather(
            provider: provider,
            places: PlacesModel(store: PlaceStore(file: directory.appending(path: "places.json")), sample: book),
            credit: CreditModel(provider: provider, credit: .none))
        await confirmation { arrived in
            await withCheckedContinuation { continuation in
                list.onForecast = { forecast, of in
                    #expect(forecast.place == place.coordinate && of == place)
                    arrived()
                    continuation.resume()
                }
                list.watch(UUID(), true)
            }
        }
    }

    /// With every core busy this may take a while, so only the time limit ends the waiting.
    @Test(.timeLimit(.minutes(1)))
    func everyPlaceSaysHowItStandsWithItsWeather() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "list-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let good = Place(
            kind: .here(near: nil), coordinate: try #require(Coordinate(latitude: 50.09, longitude: 14.42)))
        let bad = Place(
            kind: .pin(id: UUID(), name: "Hut", near: nil),
            coordinate: try #require(Coordinate(latitude: 59.91, longitude: 10.75)))
        let source = PlainSource(broken: bad.coordinate)
        let provider = ForecastProvider(source: source, store: ForecastStore(directory: directory))
        var book = PlaceBook()
        book.locate(good, at: .now)
        book.pin(bad)
        let list = PlaceListWeather(
            provider: provider,
            places: PlacesModel(store: PlaceStore(file: directory.appending(path: "places.json")), sample: book),
            credit: CreditModel(provider: provider, credit: .none))
        list.refresh()
        #expect(list.statuses == [good.id: .onItsWay, bad.id: .onItsWay])

        list.watch(UUID(), true)
        while list.statuses.values.contains(.onItsWay) {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(list.statuses[good.id] == list.rows[good.id].map { .known($0) })
        // Now is what is measured, as on the page, and so is its sky.
        let row = try #require(list.rows[good.id]), forecast = try #require(row.forecast)
        #expect(row.temperature == forecast.headline(at: row.moment)?.temperature)
        // Its page begins with the same.
        #expect(list.forecast(for: good) == forecast)
        #expect(list.forecast(for: bad) == nil)
        #expect(row.sky(WeatherFormat()) == forecast.skyWeather(
            at: row.moment, timeZone: .gmt, format: WeatherFormat()))
        #expect(list.statuses[bad.id] == .failed(.offline))
        #expect(list.rows[bad.id] == nil)
        // Looking again does not ask again.
        list.watch(UUID(), true)
        try await Task.sleep(for: .milliseconds(100))
        #expect(await source.asked == 2)
    }

    /// Rain that the page would write as zero is not in the sky of the strip either.
    @Test func faintDrizzleIsNotSeen() throws {
        let place = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let forecast = Forecast.sample(
            .faintDrizzle, at: place, date: SampleMood.faintDrizzle.moment, timeZone: zone, lifetime: 48 * 3600)
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        let hour = try #require(forecast.hours?.value.first {
            $0.precipitation != .none && !format.showsRain($0.precipitationAmount)
        })
        let row = PlaceListWeather.Row(
            temperature: hour.temperature, symbolName: hour.symbolName, condition: hour.condition,
            isDaylight: hour.isDaylight, forecast: forecast, moment: hour.date)
        #expect(row.sky(format)?.fall == SkyWeather.Fall.none)
    }

    @Test func withoutANetworkItIsTriedAgainSooner() {
        #expect(PlaceListWeather.interval(after: .offline) == RefreshPolicy.retryInterval)
        #expect(PlaceListWeather.interval(after: .unavailable(detail: "")) == 300)
        #expect(PlaceListWeather.interval(after: nil) == 300)
    }

    /// A clock that ran a day ahead and was put right must not stop the list for a day.
    @Test(arguments: [(-1.0, false), (0, false), (60, true), (300, true), (86_400, false)])
    func theListWaitsNoLongerThanItMay(ahead: TimeInterval, waits: Bool) {
        let now = Date(timeIntervalSince1970: 1_781_101_800)
        #expect(PlaceListWeather.waits(until: now + ahead, at: now) == waits)
    }
}

private actor PlainSource: WeatherSource {
    private(set) var asked = 0
    private let broken: Coordinate?

    init(broken: Coordinate? = nil) { self.broken = broken }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        asked += 1
        if place == broken { throw .offline }
        return .sample(at: place, date: .now)
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}
