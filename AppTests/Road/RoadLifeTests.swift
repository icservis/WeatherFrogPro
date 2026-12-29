import Foundation
import Testing
import WeatherFrogKit

/// How a drive lives through a day: sleep, no network, another place, and how much it asks meanwhile.
@MainActor
struct RoadLifeTests {
    private let roads = FakeRoadSource()
    private let clock = RoadClock()
    private let weather: FakeRoadWeather
    private let prague = RoadFakes.prague, brno = RoadFakes.brno, tabor = RoadFakes.tabor
    private static let warning = OfficialWarning(
        agency: "Sample", summary: "Sample", region: nil, severity: .extreme,
        detailsURL: URL(string: "https://example.com")!)

    init() { weather = FakeRoadWeather(clock: clock) }

    // MARK: Without a network

    /// A computer wakes up before its network does.
    @Test(arguments: [ForecastError.offline, .unavailable(detail: "test")])
    func whatFailedAtTheWakeComesWhenThePageIsSeenAgain(_ failure: ForecastError) async throws {
        let model = try await arrived()
        model.attention = .front
        let stops = try #require(model.drive).stops.map(\.stop.coordinate)
        for stop in stops { await weather.fail(at: stop, with: failure) }
        clock.putOn(by: 2 * 3600)
        model.attention = .front
        try await until { model.drive?.stops.allSatisfy { $0.weather == .failed(failure) } == true }
        for stop in stops { await weather.fail(at: stop, with: nil) }
        model.attention = .hidden
        clock.putOn(by: 3600)
        model.attention = .front
        try await until { model.drive?.stops.allSatisfy { $0.reading != nil } == true }
    }

    /// Nobody has to press a key, and what the page says does not change with every try.
    @Test(arguments: [Attention.front, .visible])
    func onlyTheNetworkIsWaitedForByItself(_ attention: Attention) async throws {
        for failure in [ForecastError.offline, .unavailable(detail: "test")] {
            var (knowledge, now) = try await long(hasWarnings: false)
            knowledge.attention = attention
            now += 3600
            knowledge.ask(knowledge.due(at: now), at: now, isQuiet: true)
            // The hours had run out, so this is news.
            #expect(knowledge.drive(leaving: nil, at: now).stops.allSatisfy { $0.weather == .onItsWay })
            for stop in knowledge.stops { knowledge.receive(.failure(failure), for: stop.id, at: now) }
            #expect(knowledge.due(at: now + 59, isSeenAgain: true).isEmpty)
            #expect(knowledge.due(at: now + 60).count == (failure == .offline ? knowledge.stops.count : 0))
            #expect(knowledge.due(at: now + 60, isSeenAgain: true).count == knowledge.stops.count)

            knowledge.ask(knowledge.stops, at: now + 60, isQuiet: true)
            #expect(knowledge.drive(leaving: nil, at: now + 60).stops.allSatisfy { $0.weather == .failed(failure) })
            // A person asked.
            knowledge.ask(knowledge.stops, at: now + 60)
            #expect(knowledge.drive(leaving: nil, at: now + 60).stops.allSatisfy { $0.weather == .onItsWay })
        }
    }

    @Test func aRoadWithoutNetworkIsLookedForWhenThePageIsSeenAgain() async throws {
        await roads.fail(with: .offline)
        let model = model()
        model.attention = .front
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.search == .failed(.offline) }
        await roads.fail(with: nil)
        // Another window came to the front, which is no reason to try.
        model.attention = .visible
        #expect(model.search == .failed(.offline))
        model.attention = .hidden
        model.attention = .front
        try await until { model.drive != nil }
        #expect(await roads.asked.count == 2)
    }

    // MARK: Another place

    /// Two hours on the way somebody asks again for the road from where they are.
    @Test func myLocationChosenAgainIsWhereOneIsNow() async throws {
        let device = Device(prague)
        let model = model { device.find() }
        model.to = .place(brno)
        try await until { model.isAnswered }
        device.town = tabor
        clock.putOn(by: 2 * 3600)
        model.from = .here
        model.to = .place(brno)
        #expect(model.search == .locating)
        try await until { model.drive?.from.coordinate == tabor.coordinate }
        #expect(device.asked == 2)
        #expect(await roads.asked.count == 2)
    }

    /// Nobody waits for the road that is there already.
    @Test func whoHasNotMovedKeepsTheDrive() async throws {
        let device = Device(prague)
        let model = model { device.find() }
        model.to = .place(brno)
        try await until { model.isAnswered }
        // A few minutes make no difference.
        clock.putOn(by: 10 * 60)
        model.from = .here
        #expect(model.search == .resting)
        clock.putOn(by: 10 * 60)
        model.read(2)
        model.from = .here
        try await until { model.search == .resting }
        #expect(device.asked == 2 && model.drive?.read == 2)
        // It is known anew.
        model.from = .here
        #expect(model.search == .resting)
        #expect(await roads.asked.count == 1)
    }

    @Test func goingBackAfterHoursAsksNothing() async throws {
        let device = Device(prague)
        let model = model { device.find() }
        model.to = .place(brno)
        try await until { model.isAnswered }
        clock.putOn(by: 2 * 3600)
        model.to = nil
        model.goBack()
        #expect(model.search == .resting && model.from == .here && model.to == .place(brno))
        try await Task.sleep(for: .seconds(0.1))
        #expect(device.asked == 1 && model.search == .resting && model.drive != nil)
        #expect(await roads.asked.count == 1)
    }

    // MARK: A day

    /// Minute by minute, answered at once. Nothing that ran out is told, and one never leaves in the past.
    ///
    /// In a window behind others a stop is asked for no more often than the page Today, in front as soon as its
    /// warnings have run out.
    @Test(arguments: [(Attention.visible, false, 24), (.visible, true, 48), (.front, false, 24), (.front, true, 288)])
    func howMuchADayAsks(_ attention: Attention, hasWarnings: Bool, most: Int) async throws {
        var (knowledge, now) = try await long(hasWarnings: hasWarnings)
        knowledge.attention = attention
        var asked = 0
        let start = now
        var expiry: [RoadStop.ID: Date] = [:]
        for stop in knowledge.stops { expiry[stop.id] = now + 3600 }
        for _ in 0..<(24 * 60) {
            now += 60
            for stop in knowledge.due(at: now) {
                asked += 1
                knowledge.ask([stop], at: now, isQuiet: true)
                // Their row went when they ran out, and does not flash up now.
                if attention == .visible { #expect(!knowledge.drive(leaving: nil, at: now).isRenewingWarnings) }
                knowledge.receive(.success(Self.answer(stop, at: now, hasWarnings: hasWarnings)), for: stop.id, at: now)
                expiry[stop.id] = now + 3600
            }
            let drive = knowledge.drive(leaving: start + 60, at: now)
            #expect(drive.trip.leaving >= now)
            for stop in drive.stops where stop.reading != nil { #expect(try #require(expiry[stop.id]) > now) }
        }
        #expect(knowledge.stops.count == 12)
        #expect(asked == 12 * most)
    }

    @Test func aHiddenPageAsksNothing() async throws {
        var (knowledge, now) = try await long(hasWarnings: true)
        knowledge.attention = .hidden
        #expect(knowledge.due(at: now + 7200, isSeenAgain: true).isEmpty)
        // But what runs out goes.
        #expect(knowledge.nextChange(after: now + 299) == now + 300)
    }

    // MARK: -

    /// Where the device is.
    @MainActor private final class Device {
        var town: Place
        private(set) var asked = 0

        init(_ town: Place) { self.town = town }

        func find() -> Result<Place, LocationFailure> {
            asked += 1
            return .success(Place(kind: .here(near: nil), coordinate: town.coordinate))
        }
    }

    /// Ten hours, twelve stops.
    private func long(hasWarnings: Bool) async throws -> (RoadKnowledge, Date) {
        let road = try #require(RoadFakes.road(from: prague.coordinate, to: brno.coordinate, hours: 10.1))
        let stops = await road.stops(startZone: .gmt, endZone: .gmt, towns: nil)
        var knowledge = try #require(RoadKnowledge(from: prague, to: brno, road: road, stops: stops))
        let now = Date(timeIntervalSince1970: 1_797_922_920)
        knowledge.ask(stops, at: now)
        for stop in stops {
            knowledge.receive(.success(Self.answer(stop, at: now, hasWarnings: hasWarnings)), for: stop.id, at: now)
        }
        return (knowledge, now)
    }

    /// The hours live for an hour, the warnings for five minutes.
    private static func answer(_ stop: RoadStop, at now: Date, hasWarnings: Bool) -> Forecast {
        RoadFakes.forecast(
            at: stop.coordinate, .rain, from: now, hours: 240, warnings: hasWarnings ? [warning] : [],
            warningsLifetime: 300)
    }

    private func arrived() async throws -> RoadModel {
        let model = model()
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.isAnswered }
        return model
    }

    private func model(
        locate: @escaping () async -> Result<Place, LocationFailure> = { .failure(.notFound) }
    ) -> RoadModel {
        // Never asked, for there is a credit.
        let provider = ForecastProvider(
            source: weather, store: ForecastStore(directory: .temporaryDirectory.appending(path: UUID().uuidString)))
        return RoadModel(
            roads: roads, weather: RoadWeather(source: weather, known: { _ in nil }, now: { [clock] in clock.now }),
            towns: nil, credit: CreditModel(provider: provider, credit: .none), locate: locate,
            now: { [clock] in clock.now })
    }
}

extension RoadModel {
    fileprivate var isAnswered: Bool { drive.map { !$0.stops.contains { $0.weather == .onItsWay } } ?? false }
}
