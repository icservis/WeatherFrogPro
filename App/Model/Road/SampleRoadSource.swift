#if SAMPLE_WEATHER
import Foundation
import WeatherFrogKit

/// Draws made-up roads, and remembers them for the weather along them.
actor SampleRoadSource: RoadSource {
    private let failure: RoadError?
    private let delay: TimeInterval
    private var drawn: [SampleRoad] = []

    init(failure: RoadError?, delay: TimeInterval) {
        self.failure = failure
        self.delay = delay
    }

    func road(from: Coordinate, to: Coordinate, leaving: Date) async throws(RoadError) -> Road {
        if delay > 0 {
            do { try await Task.sleep(for: .seconds(delay)) } catch { throw .cancelled }
        }
        if let failure { throw failure }
        guard let sample = SampleRoad(from: from, to: to) else { throw .noRoad }
        drawn.append(sample)
        return sample.road
    }

    /// The newest road counts where two of them meet.
    fileprivate func weather(at place: Coordinate) -> SkyHand? {
        drawn.reversed().lazy.compactMap { $0.weather(at: place) }.first
    }
}

/// Sample weather that is another one along each road, so that a drive has something to show.
struct SampleRoadWeather<Source: WeatherSource>: WeatherSource {
    let source: Source
    let roads: SampleRoadSource

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        let forecast = try await source.forecast(at: place)
        return await roads.weather(at: place)?.applied(to: forecast, hours: .infinity) ?? forecast
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { try await source.credit() }
}
#endif
