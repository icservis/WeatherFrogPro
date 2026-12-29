import Foundation
import Synchronization
import Testing
import WeatherFrogKit

/// Places and roads made by hand. None is a real road.
enum RoadFakes {
    static let prague = place("Prague", latitude: 50.09, longitude: 14.42)
    static let brno = place("Brno", latitude: 49.2, longitude: 16.61)
    static let tabor = place("Tábor", latitude: 49.41, longitude: 14.66)

    private static func place(_ name: String, latitude: Double, longitude: Double) -> Place {
        Place(town: Town(
            id: Int(latitude * 100), name: name, czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
            latitude: latitude, longitude: longitude, timeZoneIdentifier: "Europe/Prague", population: 0))!
    }

    /// A straight line. With three hours there are four stops, an hour apart.
    static func road(from: Coordinate, to: Coordinate, hours: Double = 3) -> Road? {
        let track = (0...100).map { index in
            let part = Double(index) / 100
            return (
                latitude: from.latitude + (to.latitude - from.latitude) * part,
                longitude: from.longitude + (to.longitude - from.longitude) * part)
        }
        return Road(track: track, length: 200_000, duration: hours * 3600)
    }

    /// The same weather in every hour.
    static func forecast(
        at place: Coordinate, _ condition: WeatherCondition = .clear, from start: Date, hours: Int = 48,
        lifetime: TimeInterval = 3600, warnings: [OfficialWarning] = [], warningsLifetime: TimeInterval = 3600,
        coverage: WarningReport.Coverage = .available
    ) -> Forecast {
        let isWet = condition == .rain
        let first = (start.timeIntervalSinceReferenceDate / 3600).rounded(.down) * 3600
        let made = (0..<hours).map { index in
            HourForecast(
                date: Date(timeIntervalSinceReferenceDate: first + Double(index) * 3600), condition: condition,
                symbolName: "sun.max", isDaylight: true, temperature: 10, feelsLike: 10, dewPoint: 5,
                precipitation: isWet ? .rain : .none, precipitationChance: isWet ? 0.9 : 0,
                precipitationAmount: isWet ? 2 : 0, snowfall: 0, humidity: 0.5, pressure: 1015, cloudCover: 0,
                visibility: 20_000, uvIndex: 1, wind: Wind(speed: 2, gust: nil, direction: 0))
        }
        return Forecast(
            place: place, fetchedAt: start, current: nil, hours: Expiring(made, expires: start + lifetime), days: nil,
            warnings: Expiring(
                WarningReport(coverage: coverage, warnings: warnings), expires: start + warningsLifetime))
    }
}

/// Stands still until it is put on.
final class RoadClock: Sendable {
    private let time = Mutex(Date.now)
    var now: Date { time.withLock(\.self) }
    func putOn(by seconds: TimeInterval) { time.withLock { $0 += seconds } }
}

/// Counts what it is asked, and holds its answers back until it is told.
actor FakeRoadSource: RoadSource {
    private(set) var asked: [Coordinate] = []
    private(set) var leavings: [Date] = []
    private(set) var cancelled: [Coordinate] = []
    private var failure: RoadError?
    private var isHeld = false

    func fail(with error: RoadError?) { failure = error }
    func hold(_ isHeld: Bool) { self.isHeld = isHeld }

    func road(from: Coordinate, to: Coordinate, leaving: Date) async throws(RoadError) -> Road {
        asked.append(to)
        leavings.append(leaving)
        while isHeld {
            do { try await Task.sleep(for: .milliseconds(5)) } catch {
                cancelled.append(to)
                throw .cancelled
            }
        }
        if let failure { throw failure }
        guard let road = RoadFakes.road(from: from, to: to) else { throw .noRoad }
        return road
    }
}

actor FakeRoadWeather: WeatherSource {
    private let clock: RoadClock
    private(set) var asked: [Coordinate] = []
    private var failures: [Coordinate: ForecastError] = [:]
    private var lifetime: TimeInterval = 3600
    private var warnings: (list: [OfficialWarning], lifetime: TimeInterval) = ([], 3600)
    private var isHeld = false

    init(clock: RoadClock) { self.clock = clock }

    func fail(at place: Coordinate, with error: ForecastError?) { failures[place] = error }
    func setLifetime(_ seconds: TimeInterval) { lifetime = seconds }
    func setWarnings(_ list: [OfficialWarning], lifetime: TimeInterval) { warnings = (list, lifetime) }
    func hold(_ isHeld: Bool) { self.isHeld = isHeld }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        asked.append(place)
        while isHeld { try? await Task.sleep(for: .milliseconds(5)) }
        if let failure = failures[place] { throw failure }
        return RoadFakes.forecast(
            at: place, from: clock.now, lifetime: lifetime, warnings: warnings.list,
            warningsLifetime: warnings.lifetime)
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}
