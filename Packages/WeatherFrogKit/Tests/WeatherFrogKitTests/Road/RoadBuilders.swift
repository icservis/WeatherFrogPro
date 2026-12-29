import Foundation
import Testing
@testable import WeatherFrogKit

/// The ends of the roads that these tests draw by arithmetic. None is a real road.
enum RoadEnds {
    static let prague = (latitude: 50.09, longitude: 14.42)
    static let brno = (latitude: 49.20, longitude: 16.61)
    static let split = (latitude: 43.51, longitude: 16.44)
    static let oslo = (latitude: 59.91, longitude: 10.75)
    static let trondheim = (latitude: 63.43, longitude: 10.40)
}

/// A line between two places, with a soft bend of so many degrees to one side and back.
func madeRoad(
    from start: (latitude: Double, longitude: Double), to end: (latitude: Double, longitude: Double),
    bend: Double = 0, points: Int = 500, length: Double = 100_000, hours: Double
) throws -> Road {
    let east = (end.longitude - start.longitude).remainder(dividingBy: 360)
    let track = (0..<points).map { index in
        let part = Double(index) / Double(points - 1)
        return (
            latitude: start.latitude + (end.latitude - start.latitude) * part,
            longitude: start.longitude + east * part + bend * sin(part * 2 * .pi))
    }
    return try #require(Road(track: track, length: length, duration: hours * 3600))
}

/// A drive with evenly placed stops, all of them in one zone unless told otherwise.
func madeTrip(stops count: Int, hours: Double, leaving: Date, zones: [TimeZone]) throws -> RoadTrip {
    let road = try madeRoad(from: RoadEnds.prague, to: RoadEnds.split, hours: hours)
    let stops = try (0..<count).map { index in
        let share = Double(index) / Double(count - 1)
        let point = road.point(at: share)
        return RoadStop(
            id: index, name: index == 0 ? .start : index == count - 1 ? .end : .unnamed, share: share,
            coordinate: try #require(Coordinate(latitude: point.latitude, longitude: point.longitude)),
            timeZone: zones[min(index, zones.count - 1)])
    }
    return RoadTrip(road: road, stops: stops, leaving: leaving)
}

/// An hour with weather of one kind.
func hour(_ hazard: RoadHazard, _ date: Date) -> HourForecast {
    switch hazard {
    case .dry: alertHour(date)
    case .fog: alertHour(date, condition: .fog)
    case .rain: rainHour(date)
    case .snow: alertHour(date, condition: .snow, kind: .snow, chance: 0.8, amount: 1, snowfall: 10)
    case .ice: alertHour(date, condition: .freezingRain, kind: .rain, chance: 0.8, amount: 1)
    case .storm: alertHour(date, condition: .thunderstorm, kind: .rain, chance: 0.8, amount: 5)
    }
}

/// Such weather at each stop all day long. A stop with `nil` has no forecast.
func roadForecasts(_ hazards: [RoadHazard?], from start: Date, count: Int = 48) throws -> [RoadStop.ID: Forecast] {
    var forecasts: [RoadStop.ID: Forecast] = [:]
    for (id, hazard) in hazards.enumerated() {
        guard let hazard else { continue }
        forecasts[id] = try alertForecast(madeHours(from: start, count: count) { hour(hazard, $1) }, at: start)
    }
    return forecasts
}

/// Counts what it is asked, how much of it at once, and holds its answers back until it is told.
actor RoadFakeSource: WeatherSource {
    private let clock: TestClock
    private var failures: [Coordinate: ForecastError] = [:]
    private var lifetime: TimeInterval = 3600
    private var warningsLifetime: TimeInterval = 3600
    private var coverage = WarningReport.Coverage.available
    private var isHeld = false
    private var held: [(place: Coordinate, waiter: CheckedContinuation<Void, Never>)] = []

    private(set) var places: [Coordinate] = []
    private(set) var running = 0
    private(set) var mostRunning = 0

    init(clock: TestClock) { self.clock = clock }

    func fail(at place: Coordinate, with error: ForecastError?) { failures[place] = error }
    func setLifetime(_ seconds: TimeInterval) { lifetime = seconds }
    func setWarnings(lifetime: TimeInterval, coverage: WarningReport.Coverage = .available) {
        warningsLifetime = lifetime
        self.coverage = coverage
    }
    func hold() { isHeld = true }

    /// Lets the one go that has waited longest.
    func releaseOne() {
        if !held.isEmpty { held.removeFirst().waiter.resume() }
    }

    func release(at place: Coordinate) {
        held.filter { $0.place == place }.forEach { $0.waiter.resume() }
        held.removeAll { $0.place == place }
    }

    func release() {
        isHeld = false
        held.forEach { $0.waiter.resume() }
        held = []
    }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        places.append(place)
        running += 1
        mostRunning = max(mostRunning, running)
        if isHeld { await withCheckedContinuation { held.append((place, $0)) } }
        running -= 1
        if let failure = failures[place] { throw failure }
        let made = WeatherFrogKitTests.forecast(at: place, date: clock.now, hours: lifetime)
        return Forecast(
            place: place, fetchedAt: clock.now, current: made.current, hours: made.hours, days: made.days,
            warnings: Expiring(
                WarningReport(coverage: coverage, warnings: []),
                expires: clock.now.addingTimeInterval(warningsLifetime)))
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}
