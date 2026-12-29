import Foundation
import Testing
import WeatherFrogKit

/// What the page tells at a moment, with a clock made by hand.
struct RoadKnowledgeTests {
    /// 08:02 in Prague.
    private let now = Date(timeIntervalSince1970: 1_797_922_920)
    private let hour: TimeInterval = 3600
    private var soonest: Date { now + 180 }

    @Test func atFirstNothingIsKnownButTheTimes() async throws {
        var knowledge = try await asked()
        let drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.stops.map(\.id) == [0, 1, 2, 3])
        #expect(drive.stops.allSatisfy { $0.weather == .onItsWay })
        #expect(drive.trip.leaving == soonest)
        #expect(drive.stops.last?.arrival == soonest + 3 * hour)
        #expect(drive.read == 0)
        #expect(drive.summary == nil)
        #expect(drive.warnings.isEmpty)
        // Ten days are taken for granted.
        #expect(drive.leaving == soonest...(soonest + 237 * hour))
    }

    /// The first stop that is not dry, but not before all have answered, or it would hop from stop to stop.
    @Test func itReadsTheFirstStopThatIsNotDry() async throws {
        var knowledge = try await asked()
        for id in [0, 2, 3] { answer(&knowledge, id, id == 0 ? .clear : .rain) }
        var drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.read == 0)
        #expect(drive.summary == nil)
        #expect(drive.stops[2].reading?.hazard == .rain)

        knowledge.receive(.failure(.offline), for: 1, at: now)
        drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.read == 2)
        #expect(drive.summary != nil)
        #expect(drive.stops[1].weather == .failed(.offline))

        // Asked again, the page stays where it is.
        knowledge.ask([knowledge.stops[1]], at: now)
        drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.stops[1].weather == .onItsWay)
        #expect(drive.read == 2)
        #expect(drive.summary == nil)

        knowledge.read(3)
        knowledge.read(17)
        #expect(knowledge.drive(leaving: nil, at: now).read == 3)
    }

    @Test func aTimeOfLeavingIsHeldWithinTheHours() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, hours: 24) }
        // The last hour begins at 07:00 on the next day, three hours after the last time of leaving.
        let latest = now - 120 + 20 * hour
        #expect(knowledge.drive(leaving: nil, at: now).leaving == soonest...latest)
        for (wish, leaving) in [(now - hour, soonest), (now + 5 * hour, now + 5 * hour), (now + 99 * hour, latest)] {
            let drive = knowledge.drive(leaving: wish, at: now)
            #expect(drive.trip.leaving == leaving)
            #expect(drive.stops.allSatisfy { $0.reading?.date == $0.arrival })
        }
        // Now goes on with the clock.
        #expect(knowledge.drive(leaving: nil, at: now + 181).trip.leaving == soonest + 300)
        #expect(knowledge.nextChange(after: now) == soonest + 1)
    }

    @Test func aStopBeyondTheHoursIsTooFar() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, hours: 2) }
        let drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.leaving == soonest...soonest)
        #expect(drive.stops.map { $0.weather == .tooFar } == [false, false, true, true])
        // Dry as far as it is known, which is not all the way.
        #expect(drive.summary == nil)
    }

    /// The chosen time stays, though no hours are left that would reach to it.
    @Test func expiredWeatherIsNeverKnown() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, lifetime: id == 3 ? 7200 : 3600) }
        let wish = now + 30 * hour
        #expect(knowledge.drive(leaving: wish, at: now).stops.allSatisfy { $0.reading != nil })
        #expect(knowledge.due(at: now + 3599).isEmpty)

        let later = now + 7200
        #expect(knowledge.due(at: now + 3600).map(\.id) == [0, 1, 2])
        #expect(knowledge.due(at: later).map(\.id) == [0, 1, 2, 3])
        var drive = knowledge.drive(leaving: wish, at: later)
        #expect(drive.trip.leaving == wish)
        #expect(drive.stops.allSatisfy { if case .failed(.unavailable) = $0.weather { true } else { false } })
        knowledge.ask(knowledge.due(at: later), at: later)
        #expect(knowledge.due(at: later).isEmpty)
        drive = knowledge.drive(leaving: wish, at: later)
        #expect(drive.stops.allSatisfy { $0.weather == .onItsWay })
    }

    /// Hours that arrive almost expired must not turn into a stream of calls.
    @Test func noStopIsAskedForTwiceWithinAMinute() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, lifetime: id == 0 ? 5 : 3600) }
        #expect(knowledge.nextChange(after: now) == now + 5)
        #expect(knowledge.due(at: now + 5).isEmpty)
        #expect(knowledge.nextChange(after: now + 5) == now + 60)
        #expect(knowledge.due(at: now + 60).map(\.id) == [0])
        // The clock was set back.
        #expect(knowledge.due(at: now - 60).isEmpty)
    }

    @Test func aForecastWithoutHoursIsAFailure() async throws {
        var knowledge = try await asked()
        let whole = RoadFakes.forecast(at: knowledge.stops[1].coordinate, from: now, warnings: [Self.warning])
        knowledge.receive(.success(Forecast(
            place: whole.place, fetchedAt: now, current: nil, hours: nil, days: nil, warnings: whole.warnings)),
            for: 1, at: now)
        let drive = knowledge.drive(leaving: nil, at: now)
        #expect(drive.stops[1].weather == .failed(.unavailable(detail: "the forecast has no hours")))
        #expect(drive.warnings.map(\.stops) == [[1]])
        #expect(knowledge.due(at: now + 600).isEmpty)
    }

    @Test func warningsGoWhenTheyRunOut() async throws {
        var knowledge = try await asked()
        for id in 0...3 {
            let forecast = RoadFakes.forecast(
                at: knowledge.stops[id].coordinate, from: now, warnings: [Self.warning], warningsLifetime: 100)
            knowledge.receive(.success(forecast), for: id, at: now)
        }
        #expect(knowledge.drive(leaving: nil, at: now).warnings.map(\.stops) == [[0, 1, 2, 3]])
        #expect(knowledge.nextChange(after: now) == now + 100)
        let later = knowledge.drive(leaving: nil, at: now + 100)
        #expect(later.warnings.isEmpty)
        // Nobody asks for them.
        #expect(!later.isRenewingWarnings)
        #expect(later.stops.allSatisfy { $0.reading != nil })
    }

    /// The service lets warnings live for five minutes and hours for sixty.
    @Test func warningsAreRenewedAsSoonAsTheyRunOut() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, warnings: id == 2 ? [Self.warning] : []) }
        #expect(knowledge.due(at: now + 299, isSeenAgain: true).isEmpty)
        // Only where there was a warning, unless a person comes back.
        #expect(knowledge.due(at: now + 300).map(\.id) == [2])
        #expect(knowledge.due(at: now + 300, isSeenAgain: true).map(\.id) == [0, 1, 2, 3])
        #expect(!knowledge.drive(leaving: nil, at: now + 299).isRenewingWarnings)

        // While they are asked for the page can keep their row, and the hours stay.
        knowledge.ask([knowledge.stops[2]], at: now + 300)
        #expect(knowledge.due(at: now + 300, isSeenAgain: true).map(\.id) == [0, 1, 3])
        var drive = knowledge.drive(leaving: nil, at: now + 300)
        #expect(drive.isRenewingWarnings && drive.warnings.isEmpty)
        #expect(drive.summary != nil && drive.stops[2].reading != nil)

        answer(&knowledge, 2, warnings: [Self.warning], at: now + 300)
        drive = knowledge.drive(leaving: nil, at: now + 300)
        #expect(!drive.isRenewingWarnings)
        #expect(drive.warnings.map(\.stops) == [[2]])

        // The warning is over, so there is no more reason to ask.
        answer(&knowledge, 2, at: now + 600)
        #expect(knowledge.due(at: now + 1200).isEmpty)
    }

    /// Where the renewal fails, the hours that are there are the answer, without warnings.
    @Test func warningsThatCouldNotBeRenewedAreTriedAgain() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, warnings: id == 2 ? [Self.warning] : []) }
        knowledge.ask([knowledge.stops[2]], at: now + 300)
        let rest = RoadFakes.forecast(at: knowledge.stops[2].coordinate, from: now, warningsLifetime: 300)
            .unexpired(at: now + 300)
        // The answer took long. The minute begins with it, or a slow network would be asked without a pause.
        knowledge.receive(.success(try #require(rest)), for: 2, at: now + 400)
        #expect(!knowledge.drive(leaving: nil, at: now + 400).isRenewingWarnings)
        #expect(knowledge.nextChange(after: now + 459) == now + 460)
        #expect(knowledge.due(at: now + 459).isEmpty)
        #expect(knowledge.due(at: now + 460).map(\.id) == [2])
        // The row is gone by now, and must not flash up with each try.
        knowledge.ask([knowledge.stops[2]], at: now + 460)
        #expect(!knowledge.drive(leaving: nil, at: now + 460).isRenewingWarnings)
        // Nor does that failure keep the hours from being renewed.
        knowledge.receive(.failure(.offline), for: 2, at: now + 460)
        #expect(knowledge.due(at: now + 3600).map(\.id) == [0, 1, 2, 3])
    }

    /// Warnings that arrive almost expired must not turn into a stream of calls.
    @Test func noStopIsAskedForItsWarningsTwiceWithinAMinute() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, warnings: [Self.warning], warningsLifetime: 5) }
        #expect(knowledge.due(at: now + 59).isEmpty)
        #expect(knowledge.due(at: now + 60).map(\.id) == [0, 1, 2, 3])
    }

    @Test func whereThereIsNoWarningServiceNothingIsRenewed() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, coverage: .unsupported) }
        #expect(knowledge.due(at: now + 1800, isSeenAgain: true).isEmpty)
    }

    /// Nobody picked a stop, and the page read the first wet one.
    @Test func theStopThatIsReadStaysWhenTheHoursRunOut() async throws {
        var knowledge = try await asked()
        for id in 0...3 { answer(&knowledge, id, id == 3 ? .rain : .clear) }
        #expect(knowledge.drive(leaving: nil, at: now).read == 3)
        #expect(knowledge.drive(leaving: nil, at: now + 3600).read == 3)
        knowledge.ask(knowledge.stops, at: now + 3600)
        for id in 0...3 { knowledge.receive(.failure(.offline), for: id, at: now + 3600) }
        #expect(knowledge.drive(leaving: nil, at: now + 3600).read == 3)
    }

    private static let warning = OfficialWarning(
        agency: "Sample", summary: "Sample", region: nil, severity: .minor,
        detailsURL: URL(string: "https://example.com")!)

    private func asked() async throws -> RoadKnowledge {
        let (from, to) = (RoadFakes.prague, RoadFakes.brno)
        let road = try #require(RoadFakes.road(from: from.coordinate, to: to.coordinate))
        let stops = await road.stops(startZone: from.timeZone, endZone: to.timeZone, towns: nil)
        var knowledge = try #require(RoadKnowledge(from: from, to: to, road: road, stops: stops))
        knowledge.ask(stops, at: now)
        return knowledge
    }

    private func answer(
        _ knowledge: inout RoadKnowledge, _ id: RoadStop.ID, _ condition: WeatherCondition = .clear, hours: Int = 48,
        lifetime: TimeInterval = 3600, warnings: [OfficialWarning] = [], warningsLifetime: TimeInterval = 300,
        coverage: WarningReport.Coverage = .available, at date: Date? = nil
    ) {
        knowledge.receive(.success(RoadFakes.forecast(
            at: knowledge.stops[id].coordinate, condition, from: date ?? now, hours: hours, lifetime: lifetime,
            warnings: warnings, warningsLifetime: warningsLifetime, coverage: coverage)),
            for: id, at: date ?? now)
    }
}
