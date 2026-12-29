import Foundation
import Testing
import WeatherFrogKit

/// The three rules at the top of `RoadModel`, with sources that count what they are asked.
@MainActor
struct RoadModelTests {
    private let roads = FakeRoadSource()
    private let clock = RoadClock()
    private let weather: FakeRoadWeather
    private let prague = RoadFakes.prague, brno = RoadFakes.brno, tabor = RoadFakes.tabor

    init() { weather = FakeRoadWeather(clock: clock) }

    @Test func theRoadIsLookedForOnceBothEndsAreThere() async throws {
        let model = model()
        #expect(model.from == .here)
        model.from = .place(prague)
        #expect(model.search == .resting)
        model.to = .place(brno)
        #expect(model.search == .finding)
        try await until { model.isAnswered }
        let drive = try #require(model.drive)
        #expect(model.search == .resting)
        #expect(drive.from == prague && drive.to == brno)
        #expect(drive.stops.count == 4 && drive.stops.allSatisfy { $0.reading != nil })
        #expect(await roads.asked == [brno.coordinate])
        #expect(await roads.leavings == [drive.trip.leaving])
        #expect(await weather.asked.count == 4)
    }

    @Test func anotherTimeOfLeavingAsksNothing() async throws {
        let model = try await arrived()
        let range = try #require(model.drive?.leaving)
        for minutes in stride(from: 0.0, to: 24 * 60, by: 15) {
            model.leave(at: range.lowerBound + minutes * 60)
            #expect(model.drive?.trip.leaving == range.lowerBound + minutes * 60)
            #expect(model.isAnswered)
        }
        model.leave(at: .distantFuture)
        #expect(model.drive?.trip.leaving == range.upperBound)
        model.leave(at: .distantPast)
        #expect(model.drive?.trip.leaving == model.drive?.leaving.lowerBound)
        model.read(2)
        #expect(model.drive?.read == 2)
        try await Task.sleep(for: .seconds(0.2))
        #expect(await roads.asked.count == 1)
        #expect(await weather.asked.count == 4)
    }

    /// A person goes on typing while the first destination is still asked for.
    @Test func onlyTheNewestQuestionCounts() async throws {
        await roads.hold(true)
        let model = model()
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { await roads.asked.count == 1 }
        model.to = .place(tabor)
        // The same once more starts nothing anew.
        model.to = .place(tabor)
        try await until { await roads.cancelled == [brno.coordinate] }
        #expect(model.search == .finding)
        await roads.hold(false)
        try await until { model.isAnswered }
        #expect(model.drive?.to == tabor)
        #expect(await roads.asked == [brno.coordinate, tabor.coordinate])
    }

    @Test func turningTheDriveRoundAsksOnce() async throws {
        let model = try await arrived()
        model.from = .place(brno)
        model.to = .place(prague)
        try await until { model.drive?.to == prague }
        #expect(await roads.asked == [brno.coordinate, prague.coordinate])
    }

    @Test func theDriveStaysUntilAnotherRoadIsFound() async throws {
        let model = try await arrived()
        let drive = model.drive
        await roads.fail(with: .noRoad)
        model.to = .place(tabor)
        try await until { model.search == .failed(.noRoad) }
        #expect(model.drive == drive)
        // The ends of the drive that is there.
        model.to = .place(brno)
        #expect(model.search == .resting)
        try await Task.sleep(for: .seconds(0.1))
        #expect(await roads.asked.count == 2)
    }

    @Test func goingBackEndsTheLooking() async throws {
        let model = try await arrived()
        await roads.hold(true)
        model.to = .place(tabor)
        try await until { await roads.asked.count == 2 }
        model.from = nil
        #expect(model.search == .resting)
        model.goBack()
        #expect(model.from == .place(prague) && model.to == .place(brno))
        #expect(model.search == .resting)
        try await until { await roads.cancelled == [tabor.coordinate] }
        #expect(model.drive?.to == brno)
        #expect(await roads.asked.count == 2)
    }

    @Test func afterTheEndNothingGoesOn() async throws {
        await weather.hold(true)
        let model = model()
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { await weather.asked.count == 3 }
        model.end()
        #expect(model.drive == nil && model.to == nil && model.from == .here && model.search == .resting)
        await weather.hold(false)
        try await Task.sleep(for: .seconds(0.2))
        #expect(model.drive == nil)
        // The fourth stop was still waiting for its turn.
        #expect(await weather.asked.count == 3)
    }

    /// A window may go without `end()`.
    @Test func aModelThatIsLetGoAsksNoMore() async throws {
        await roads.hold(true)
        var model: RoadModel? = model()
        weak let looking = model
        model?.from = .place(prague)
        model?.to = .place(brno)
        try await until { await roads.asked.count == 1 }
        model = nil
        #expect(looking == nil)
        try await until { await roads.cancelled == [brno.coordinate] }

        await roads.hold(false)
        await weather.hold(true)
        model = self.model()
        weak let asking = model
        model?.from = .place(prague)
        model?.to = .place(brno)
        try await until { await weather.asked.count == 3 }
        model = nil
        try await until { asking == nil }
        await weather.hold(false)
        try await Task.sleep(for: .seconds(0.2))
        #expect(await weather.asked.count == 3)
    }

    /// The system's question for the permission may stand there for long.
    @Test func aModelThatIsLetGoDoesNotWaitForThePosition() async throws {
        var answer: CheckedContinuation<Void, Never>?
        var model: RoadModel? = model(locate: {
            await withCheckedContinuation { answer = $0 }
            return .success(RoadFakes.prague)
        })
        weak let gone = model
        model?.to = .place(brno)
        try await until { answer != nil }
        model?.end()
        model = nil
        #expect(gone == nil)
        answer?.resume()
        try await Task.sleep(for: .seconds(0.1))
        #expect(await roads.asked.isEmpty)
    }

    @Test func aTryAgainFindsTheRoad() async throws {
        await roads.fail(with: .offline)
        let model = model()
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.search == .failed(.offline) }
        await roads.fail(with: nil)
        model.findAgain()
        #expect(model.search == .finding)
        try await until { model.isAnswered }
        // There is nothing to try again now.
        model.findAgain()
        #expect(model.search == .resting)
        #expect(await roads.asked.count == 2)
    }

    @Test func nobodyDrivesToWhereTheyAre() async throws {
        let model = model()
        model.from = .place(prague)
        model.to = .place(prague)
        try await until { model.search == .failed(.noRoad) }
        #expect(await roads.asked.isEmpty)
    }

    // MARK: My location

    @Test func theDriveStartsWhereThePersonIs() async throws {
        let here = Place(kind: .here(near: nil), coordinate: tabor.coordinate)
        let model = model(locate: { .success(here) })
        model.to = .place(brno)
        #expect(model.search == .locating)
        try await until { model.isAnswered }
        #expect(model.drive?.from == here)
        #expect(model.from == .here)
    }

    @Test(arguments: [LocationFailure.denied, .restricted, .switchedOff, .notFound])
    func withoutAPositionThePageIsTold(failure: LocationFailure) async throws {
        let model = model(locate: { .failure(failure) })
        model.to = .place(brno)
        try await until { model.search == .noLocation(failure) }
        #expect(await roads.asked.isEmpty)
        model.from = .place(prague)
        try await until { model.isAnswered }
    }

    /// The app went out of sight while it looked for the device.
    @Test func theLookingGoesOnWhenThePageIsSeenAgain() async throws {
        let here = Place(kind: .here(near: nil), coordinate: tabor.coordinate)
        var answers: [Result<Place, LocationFailure>] = [.failure(.cancelled), .success(here)]
        let model = model(locate: { answers.removeFirst() })
        model.to = .place(brno)
        try await until { model.search == .noLocation(.cancelled) }
        model.attention = .front
        try await until { model.isAnswered }
        #expect(model.drive?.from == here)
    }

    // MARK: The weather

    @Test func askingAgainAsksOnlyForWhatIsMissing() async throws {
        let road = try #require(RoadFakes.road(from: prague.coordinate, to: brno.coordinate))
        let stop = await road.stops(startZone: .gmt, endZone: .gmt, towns: nil)[1]
        await weather.fail(at: stop.coordinate, with: .unavailable(detail: "test"))
        let model = try await arrived()
        #expect(model.drive?.stops[1].weather == .failed(.unavailable(detail: "test")))
        #expect(model.drive?.stops.count { $0.reading != nil } == 3)
        // Dry elsewhere, but not known to be dry all the way.
        #expect(model.drive?.summary == nil)
        // A failure is not tried again by itself.
        model.attention = .front
        #expect(model.isAnswered)

        await weather.fail(at: stop.coordinate, with: nil)
        model.askAgain()
        #expect(model.drive?.stops[1].weather == .onItsWay)
        try await until { model.isAnswered }
        #expect(model.drive?.stops[1].reading != nil)
        #expect(await weather.asked.count == 5)
        #expect(await weather.asked.last == stop.coordinate)
    }

    /// Nothing expired is shown, also while nobody is looking, and then nothing is asked either.
    @Test func expiredWeatherGoesWithoutARequest() async throws {
        await weather.setLifetime(1)
        let model = try await arrived()
        #expect(model.drive?.stops.allSatisfy { $0.reading != nil } == true)
        clock.putOn(by: 2)
        try await until { model.drive?.stops.allSatisfy { $0.reading == nil } == true }
        #expect(model.isAnswered)
        // Asked a moment ago, so not at once either when somebody looks.
        model.attention = .front
        try await Task.sleep(for: .seconds(0.1))
        #expect(await weather.asked.count == 4)
    }

    @Test func expiredWeatherIsAskedForAgainWhenThePageIsSeen() async throws {
        let model = try await arrived()
        let wish = clock.now + 30 * 3600
        model.leave(at: wish)
        clock.putOn(by: 2 * 3600)
        model.attention = .front
        #expect(model.drive?.stops.allSatisfy { $0.weather == .onItsWay } == true)
        try await until { model.isAnswered }
        #expect(model.drive?.stops.allSatisfy { $0.reading != nil } == true)
        #expect(model.drive?.trip.leaving == wish)
        #expect(await weather.asked.count == 8)
        #expect(await roads.asked.count == 1)
    }

    /// They live for five minutes, the hours for an hour.
    @Test func warningsAreAskedForAgainWhenThePageIsSeen() async throws {
        await weather.setWarnings([Self.warning], lifetime: 300)
        let model = try await arrived()
        #expect(model.drive?.warnings.map(\.stops) == [[0, 1, 2, 3]])
        clock.putOn(by: 301)
        await weather.hold(true)
        model.attention = .front
        #expect(model.drive?.warnings.isEmpty == true && model.drive?.isRenewingWarnings == true)
        // The weather stays while they are on their way.
        #expect(model.isAnswered && model.drive?.summary != nil)
        await weather.hold(false)
        try await until { model.drive?.warnings.map(\.stops) == [[0, 1, 2, 3]] }
        #expect(model.drive?.isRenewingWarnings == false)
        #expect(await weather.asked.count == 8)
        #expect(await roads.asked.count == 1)
    }

    /// The page may work out the drive again a moment before the timer notices that they have run out. The row must
    /// not go for that moment, nor may the timer be put off to the next change.
    @Test func warningsAreRenewedWhileThePageIsSeen() async throws {
        await weather.setWarnings([Self.warning], lifetime: 300)
        let model = try await arrived()
        model.attention = .front
        clock.putOn(by: 301)
        await weather.hold(true)
        model.read(2)
        #expect(model.drive?.warnings.isEmpty == true && model.drive?.isRenewingWarnings == true)
        await weather.hold(false)
        try await until { model.drive?.warnings.map(\.stops) == [[0, 1, 2, 3]] }
        #expect(model.drive?.isRenewingWarnings == false)
        #expect(await weather.asked.count == 8)
    }

    /// Without the network their row goes, the hours stay.
    @Test func warningsThatCannotBeRenewedGo() async throws {
        await weather.setWarnings([Self.warning], lifetime: 300)
        let model = try await arrived()
        for stop in try #require(model.drive).stops { await weather.fail(at: stop.stop.coordinate, with: .offline) }
        clock.putOn(by: 301)
        model.attention = .front
        #expect(model.drive?.isRenewingWarnings == true)
        try await until { model.drive?.isRenewingWarnings == false }
        #expect(model.drive?.warnings.isEmpty == true)
        #expect(model.drive?.stops.allSatisfy { $0.reading != nil } == true)
    }

    /// The computer slept with the page open. The timer finds out by itself what has run out.
    @Test func expiredWeatherIsAskedForAgainWhileThePageIsSeen() async throws {
        await weather.setLifetime(1)
        let model = model()
        model.attention = .front
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.isAnswered }
        await weather.setLifetime(3600)
        clock.putOn(by: 61)
        try await until { await weather.asked.count == 8 }
        try await until { model.drive?.stops.allSatisfy { $0.reading != nil } == true }
    }

    /// The app has the weather of the start already, and the road takes it from there.
    @Test func whatTheAppHasIsNotAskedFor() async throws {
        let known = RoadFakes.forecast(at: prague.coordinate, .rain, from: clock.now)
        let model = model(known: { $0 == known.place ? known : nil })
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.isAnswered }
        #expect(model.drive?.stops[0].reading?.hazard == .rain)
        #expect(await weather.asked.count == 3)
        #expect(await !weather.asked.contains(prague.coordinate))
    }

    private static let warning = OfficialWarning(
        agency: "Sample", summary: "Sample", region: nil, severity: .extreme,
        detailsURL: URL(string: "https://example.com")!)

    private func arrived() async throws -> RoadModel {
        let model = model()
        model.from = .place(prague)
        model.to = .place(brno)
        try await until { model.isAnswered }
        return model
    }

    private func model(
        known: @escaping @Sendable (Coordinate) -> Forecast? = { _ in nil },
        locate: @escaping () async -> Result<Place, LocationFailure> = { .failure(.notFound) }
    ) -> RoadModel {
        // Never asked, for there is a credit.
        let directory = FileManager.default.temporaryDirectory.appending(path: "road-\(UUID().uuidString)")
        let provider = ForecastProvider(source: weather, store: ForecastStore(directory: directory))
        return RoadModel(
            roads: roads, weather: RoadWeather(source: weather, known: { known($0) }, now: { [clock] in clock.now }),
            towns: nil,
            credit: CreditModel(provider: provider, credit: .none), locate: locate,
            now: { [clock] in clock.now })
    }
}

extension RoadModel {
    /// Every stop of the drive has an answer, a good one or a bad one.
    fileprivate var isAnswered: Bool { drive.map { !$0.stops.contains { $0.weather == .onItsWay } } ?? false }
}
