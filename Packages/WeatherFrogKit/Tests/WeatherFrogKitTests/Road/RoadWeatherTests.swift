import Foundation
import Testing
@testable import WeatherFrogKit

/// A fake service, a clock moved by hand, and a drive with eight stops.
private struct Harness {
    let clock = TestClock()
    let source: RoadFakeSource
    let weather: RoadWeather
    let trip: RoadTrip

    init(known: @escaping @Sendable (Coordinate) async -> Forecast? = { _ in nil }) throws {
        source = RoadFakeSource(clock: clock)
        weather = RoadWeather(source: source, known: known, now: { [clock] in clock.now })
        trip = try madeTrip(stops: 8, hours: 7, leaving: clock.now, zones: [.gmt])
    }

    func all(askingNow: Bool = false, of stops: [RoadStop]? = nil) async -> [RoadWeather.Answer] {
        var answers: [RoadWeather.Answer] = []
        for await answer in await weather.answers(for: stops ?? trip.stops, askingNow: askingNow) {
            answers.append(answer)
        }
        return answers
    }

    /// Until so many questions have reached the service.
    func waitForCalls(_ count: Int) async throws {
        while await source.places.count < count {
            // Lets the time limit end the test if they never come.
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// Time for a question that must not come.
    func settle() async { for _ in 0..<200 { await Task.yield() } }
}

extension RoadWeather.Answer {
    fileprivate var forecast: Forecast? { try? result.get() }
    fileprivate var error: ForecastError? { if case .failure(let error) = result { error } else { nil } }
}

@Suite(.timeLimit(.minutes(1))) struct RoadWeatherTests {
    private let refused = ForecastError.notPermitted(detail: "Refused 1")

    @Test func everyStopAnswersOnce() async throws {
        let harness = try Harness()
        let answers = await harness.all()
        #expect(answers.map(\.stop).sorted() == Array(0..<8))
        for answer in answers {
            #expect(answer.forecast?.place == harness.trip.stops[answer.stop].coordinate)
        }
        #expect(await harness.source.places.count == 8)
    }

    @Test func threeAtATime() async throws {
        let harness = try Harness()
        await harness.source.hold()
        let task = Task { await harness.all() }
        try await harness.waitForCalls(3)
        await harness.settle()
        #expect(await harness.source.places.count == 3)
        await harness.source.releaseOne()
        try await harness.waitForCalls(4)
        await harness.settle()
        #expect(await harness.source.places.count == 4)
        await harness.source.release()
        #expect(await task.value.count == 8)
        #expect(await harness.source.mostRunning == 3)
    }

    /// Two drives together, and what they share is asked for once.
    @Test func threeAtATimeForTwoDrives() async throws {
        let harness = try Harness()
        await harness.source.hold()
        let one = Task { await harness.all() }
        try await harness.waitForCalls(3)
        let two = Task { await harness.all(of: harness.trip.stops.reversed()) }
        await harness.settle()
        #expect(await harness.source.places.count == 3)
        await harness.source.release()
        #expect(await one.value.compactMap(\.forecast).count == 8)
        #expect(await two.value.compactMap(\.forecast).count == 8)
        #expect(await harness.source.places.count == 8)
        #expect(await harness.source.mostRunning == 3)
    }

    /// Two places are free as soon as two of the old questions are answered, whichever is the slow one.
    @Test(arguments: 0..<3)
    func aSlowQuestionOfAnOldDriveHoldsOnlyItsOwnPlace(slow: Int) async throws {
        let harness = try Harness()
        let stops = harness.trip.stops
        await harness.source.hold()
        let old = Task { await harness.all(of: Array(stops.prefix(3))) }
        try await harness.waitForCalls(3)
        old.cancel()
        _ = await old.value
        let new = Task { await harness.all(of: Array(stops.suffix(5))) }
        await harness.settle()
        for index in 0..<3 where index != slow { await harness.source.release(at: stops[index].coordinate) }
        // Without the slow one, the others go on one after the other.
        for count in 4...8 {
            try await harness.waitForCalls(count)
            await harness.source.release(at: harness.source.places[count - 1])
        }
        #expect(await new.value.compactMap(\.forecast).count == 5)
        #expect(await harness.source.mostRunning == 3)
        await harness.source.release()
    }

    @Test func eachAnswerComesByItself() async throws {
        let harness = try Harness()
        await harness.source.hold()
        var answers = await harness.weather.answers(for: harness.trip.stops, askingNow: false).makeAsyncIterator()
        try await harness.waitForCalls(3)
        await harness.source.releaseOne()
        #expect(await answers.next()?.forecast != nil)
        await harness.source.release()
    }

    @Test func anotherTimeOfLeavingAsksNothing() async throws {
        let harness = try Harness()
        let forecasts = Dictionary(uniqueKeysWithValues: await harness.all().map { ($0.stop, $0.forecast) })
            .compactMapValues(\.self)
        var trip = harness.trip
        #expect(trip.readings(forecasts, at: harness.clock.now).count == 8)
        trip.leaving += 5 * 3600
        #expect(trip.readings(forecasts, at: harness.clock.now).count == 8)
        #expect(await harness.all(of: trip.stops).compactMap(\.forecast).count == 8)
        #expect(await harness.source.places.count == 8)
    }

    @Test func keptUntilTheHoursExpire() async throws {
        let harness = try Harness()
        await harness.source.setLifetime(600)
        _ = await harness.all()
        harness.clock.advance(by: 599)
        #expect(await harness.all(askingNow: true).count == 8)
        #expect(await harness.source.places.count == 8)
        harness.clock.advance(by: 1)
        _ = await harness.all()
        #expect(await harness.source.places.count == 16)
    }

    /// The service lets warnings live for five minutes and hours for sixty.
    @Test func warningsThatHaveRunOutAreAskedForAgain() async throws {
        let harness = try Harness()
        await harness.source.setWarnings(lifetime: 300)
        _ = await harness.all()
        harness.clock.advance(by: 299)
        _ = await harness.all()
        #expect(await harness.source.places.count == 8)
        harness.clock.advance(by: 1)
        #expect(await harness.all().compactMap(\.forecast?.warnings).count == 8)
        #expect(await harness.source.places.count == 16)
    }

    /// Without a warning service there is nothing to renew.
    @Test func whereThereIsNoWarningServiceTheHoursAreEnough() async throws {
        let harness = try Harness()
        await harness.source.setWarnings(lifetime: 300, coverage: .unsupported)
        _ = await harness.all()
        harness.clock.advance(by: 1800)
        #expect(await harness.all().compactMap(\.forecast?.hours).count == 8)
        #expect(await harness.source.places.count == 8)
    }

    @Test func warningsThatTheAppHasNoMoreAreAskedForAgain() async throws {
        let clock = TestClock()
        let start = try madeTrip(stops: 8, hours: 7, leaving: clock.now, zones: [.gmt]).stops[0].coordinate
        let old = forecast(at: start, date: clock.now.addingTimeInterval(-360), warnings: 300)
        let harness = try Harness(known: { $0 == start ? old : nil })
        #expect(await harness.all().compactMap(\.forecast?.warnings).count == 8)
        #expect(await harness.source.places.count == 8)
    }

    /// Warnings that come almost expired must not turn into a stream of calls.
    @Test func noPlaceIsAskedForItsWarningsTwiceWithinAMinute() async throws {
        let harness = try Harness()
        await harness.source.setWarnings(lifetime: 5)
        _ = await harness.all()
        harness.clock.advance(by: 59)
        #expect(await harness.all().compactMap(\.forecast).count == 8)
        #expect(await harness.source.places.count == 8)
    }

    /// Hours without warnings are better than an error, and the service is still left alone.
    @Test(arguments: [ForecastError.offline, .notPermitted(detail: "Refused 1"), .unavailable(detail: "Broken 1")])
    func theHoursStayWhenTheWarningsCannotBeRenewed(error: ForecastError) async throws {
        let harness = try Harness()
        await harness.source.setWarnings(lifetime: 300)
        _ = await harness.all()
        for stop in harness.trip.stops { await harness.source.fail(at: stop.coordinate, with: error) }
        harness.clock.advance(by: 300)
        let answers = await harness.all()
        #expect(answers.map(\.stop).sorted() == Array(0..<8))
        #expect(answers.allSatisfy { $0.forecast?.hours != nil && $0.forecast?.warnings == nil })
        let calls = await harness.source.places.count - 8
        #expect(error == .unavailable(detail: "Broken 1") ? calls == 8 : calls <= 3)
    }

    @Test func whatTheAppHasIsNotAskedFor() async throws {
        let clock = TestClock()
        let start = try madeTrip(stops: 8, hours: 7, leaving: clock.now, zones: [.gmt]).stops[0].coordinate
        let end = try madeTrip(stops: 8, hours: 7, leaving: clock.now, zones: [.gmt]).stops[7].coordinate
        let stored = forecast(at: end, date: clock.now, current: 60)
        // The one of the start has no hours any more.
        let old = forecast(at: start, date: clock.now.addingTimeInterval(-7200), days: 9000)
        let harness = try Harness(known: { $0 == end ? stored : $0 == start ? old : nil })
        let answers = await harness.all()
        #expect(answers.first?.stop == 7)
        #expect(answers.first?.forecast == stored)
        #expect(await harness.source.places.count == 7)
        #expect(await harness.source.places.contains(end) == false)
    }

    @Test func aFaultIsThatOfOneStop() async throws {
        let harness = try Harness()
        let broken = ForecastError.unavailable(detail: "Broken 1")
        await harness.source.fail(at: harness.trip.stops[2].coordinate, with: broken)
        let answers = await harness.all()
        #expect(answers.filter { $0.error == broken }.map(\.stop) == [2])
        #expect(answers.compactMap(\.forecast).count == 7)
        // Only this one is asked for again.
        await harness.source.fail(at: harness.trip.stops[2].coordinate, with: nil)
        #expect(await harness.all().compactMap(\.forecast).count == 8)
        #expect(await harness.source.places.count == 9)
    }

    @Test(arguments: [ForecastError.offline, .notPermitted(detail: "Refused 1")])
    func whatIsTheSameEverywhereEndsTheAsking(error: ForecastError) async throws {
        let harness = try Harness()
        for stop in harness.trip.stops { await harness.source.fail(at: stop.coordinate, with: error) }
        let answers = await harness.all()
        #expect(answers.map(\.stop).sorted() == Array(0..<8))
        #expect(answers.allSatisfy { $0.error == error })
        #expect(await harness.source.places.count <= 3)
    }

    @Test func aMinuteOfPauseAfterARefusal() async throws {
        let harness = try Harness()
        for stop in harness.trip.stops { await harness.source.fail(at: stop.coordinate, with: refused) }
        _ = await harness.all()
        let calls = await harness.source.places.count
        for stop in harness.trip.stops { await harness.source.fail(at: stop.coordinate, with: nil) }
        harness.clock.advance(by: 59)
        #expect(await harness.all().allSatisfy { $0.error == refused })
        #expect(await harness.source.places.count == calls)
        // A person may ask at once, and an answer ends the pause.
        #expect(await harness.all(askingNow: true, of: [harness.trip.stops[0]]).first?.forecast != nil)
        #expect(await harness.all().compactMap(\.forecast).count == 8)
    }

    @Test func thePauseEndsByItself() async throws {
        let harness = try Harness()
        let first = [harness.trip.stops[0]]
        await harness.source.fail(at: first[0].coordinate, with: refused)
        _ = await harness.all(of: first)
        await harness.source.fail(at: first[0].coordinate, with: nil)
        harness.clock.advance(by: 60)
        #expect(await harness.all(of: first).first?.forecast != nil)
    }

    /// A neighbour that was on its way already says nothing about what came after the refusal.
    @Test(arguments: [[0, 1], [1, 0]])
    func aQuestionFromBeforeTheRefusalDoesNotEndThePause(order: [Int]) async throws {
        let harness = try Harness()
        let stops = harness.trip.stops
        await harness.source.hold()
        await harness.source.fail(at: stops[0].coordinate, with: refused)
        let task = Task { await harness.all(of: Array(stops.prefix(2))) }
        try await harness.waitForCalls(2)
        for index in order {
            await harness.source.release(at: stops[index].coordinate)
            await harness.settle()
        }
        _ = await task.value
        await harness.source.release()
        #expect(await harness.all(of: Array(stops.suffix(3))).allSatisfy { $0.error == refused })
        #expect(await harness.source.places.count == 2)
    }

    @Test func noPauseWithoutANetwork() async throws {
        let harness = try Harness()
        let first = [harness.trip.stops[0]]
        await harness.source.fail(at: first[0].coordinate, with: .offline)
        _ = await harness.all(of: first)
        await harness.source.fail(at: first[0].coordinate, with: nil)
        #expect(await harness.all(of: first).first?.forecast != nil)
    }

    @Test func cancellingStopsTheAsking() async throws {
        let harness = try Harness()
        await harness.source.hold()
        let task = Task { await harness.all() }
        try await harness.waitForCalls(3)
        task.cancel()
        _ = await task.value
        await harness.source.release()
        await harness.settle()
        #expect(await harness.source.places.count == 3)
        // What was under way is kept.
        _ = await harness.all()
        #expect(await harness.source.places.count == 8)
    }

    /// Without a limit three of them would hold all the places until the app is started anew.
    @Test func aQuestionThatNeverEndsGivesItsPlaceFree() async throws {
        let harness = try Harness()
        let weather = RoadWeather(
            source: harness.source, known: { _ in nil }, now: { [clock = harness.clock] in clock.now },
            patience: .milliseconds(500))
        let three = Array(harness.trip.stops.prefix(3))
        await harness.source.hold()
        for await answer in await weather.answers(for: three, askingNow: false) {
            #expect(answer.error == .unavailable(detail: "No answer within 0.5 seconds"))
        }
        // The three still hang there, and a person asks again.
        let again = Task {
            var count = 0
            for await answer in await weather.answers(for: three, askingNow: true) where answer.forecast != nil {
                count += 1
            }
            return count
        }
        try await harness.waitForCalls(6)
        await harness.source.release()
        #expect(await again.value == 3)
    }

    @Test func twoStopsOfOnePlace() async throws {
        let harness = try Harness()
        let stop = harness.trip.stops[0]
        let twin = RoadStop(id: 1, name: .end, share: 1, coordinate: stop.coordinate, timeZone: .gmt)
        #expect(await harness.all(of: [stop, twin]).map(\.stop) == [0, 1])
        #expect(await harness.source.places.count == 1)
    }

    @Test func whatComesExpiredIsNoWeather() async throws {
        let harness = try Harness()
        let source = FakeSource(clock: harness.clock)
        await source.setLifetime(0)
        let weather = RoadWeather(source: source, known: { _ in nil }, now: { [clock = harness.clock] in clock.now })
        for await answer in await weather.answers(for: [harness.trip.stops[0]], askingNow: false) {
            #expect(answer.error == .unavailable(detail: "The forecast had already expired when it arrived"))
        }
    }

    @Test func noStopsNoAnswers() async throws {
        #expect(await (try Harness()).all(of: []).isEmpty)
    }
}
