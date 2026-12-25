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
}

private struct PlainSource: WeatherSource {
    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast { .sample(at: place, date: .now) }
    func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}
