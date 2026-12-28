import Foundation
import Testing
import WeatherFrogKit

@MainActor
struct AlertsModelTests {
    private let center = FakeCenter()
    private let refresh = FakeRefresh()
    private let weather = FakeWeather()
    private let defaults: UserDefaults
    private let name = FakeName()

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "alerts-\(UUID().uuidString)"))
    }

    private func model() -> AlertsModel {
        AlertsModel(
            center: center, refresh: refresh,
            surroundings: .init(
                place: { [weather] in weather.place }, name: { [name] _ in name.text },
                format: { WeatherFormat(locale: Locale(identifier: "en_GB")) },
                forecast: { [weather] _ in try await weather.answer() }, now: { [weather] in weather.now }),
            defaults: defaults)
    }

    // MARK: Permission

    @Test func nothingIsAskedBeforeItIsTurnedOn() async {
        let model = model()
        #expect(model.state == .off)
        await model.review()
        model.keepWatching()
        await model.runInBackground()
        model.receive(weather.forecast, for: weather.place!)
        #expect(center.asked == 0 && refresh.asked == 0 && weather.asked == 0 && center.added.isEmpty)
    }

    @Test func turningOnAsksAndSchedules() async throws {
        let model = model()
        await model.turnOn()
        #expect(model.state == .on)
        #expect(center.asked == 1 && refresh.asked == 1)
        let message = try #require(center.added.first)
        #expect(center.added.count == 1)
        #expect(message.title == "Praha")
        #expect(message.body == "Rain from 18:00, about 6 mm.")
        #expect(message.hasSound)
        #expect(message.delay == 30 * 60)
        // Saved for the next launch, which asks nothing.
        let next = self.model()
        #expect(next.state == .on)
        await next.check()
        #expect(center.asked == 1 && center.added.count == 1)
    }

    @Test func refusedStaysRefusedUntilTheSettingsChange() async {
        center.answer = .refused
        let model = model()
        await model.turnOn()
        #expect(model.state == .refused)
        #expect(weather.asked == 0 && refresh.asked == 0)
        center.answer = .allowed
        await model.review()
        #expect(model.state == .on)
        #expect(refresh.asked == 1)
        // And back, found out in the background.
        center.answer = .refused
        await model.runInBackground()
        #expect(model.state == .refused)
        // Once, when it was allowed again.
        #expect(weather.asked == 1)
        #expect(center.asked == 1)
    }

    @Test func turnedOffWhileTheQuestionIsOpen() async throws {
        center.isHeld = true
        let model = model()
        let turning = Task { await model.turnOn() }
        try await until { model.state == .asking }
        model.turnOff()
        center.release()
        await turning.value
        #expect(model.state == .off)
        #expect(self.model().state == .off)
        #expect(center.added.isEmpty)
    }

    @Test func aBackupOnANewDeviceIsOff() async {
        defaults.set(true, forKey: "alertsOn")
        center.answer = .notAsked
        let model = model()
        await model.review()
        #expect(model.state == .off)
        #expect(center.asked == 0)
    }

    @Test func turningOffTakesEverythingBack() async {
        let model = model()
        await model.turnOn()
        model.turnOff()
        #expect(center.removedWaiting == center.added.map(\.id))
        #expect(refresh.stopped == 1)
        #expect(self.model().state == .off)
    }

    // MARK: Forecasts

    @Test func onlyAForecastForItsPlaceCounts() async throws {
        let model = model()
        weather.hasFailed = true
        await model.turnOn()
        #expect(center.added.isEmpty)
        model.receive(weather.forecast, for: place("Oslo", id: 2))
        try await Task.sleep(for: .milliseconds(50))
        #expect(center.added.isEmpty)
        model.receive(weather.forecast, for: weather.place!)
        try await until { center.added.count == 1 }
    }

    @Test func manyForecastsAtOnceGiveOneNotification() async throws {
        let model = model()
        weather.hasFailed = true
        await model.turnOn()
        for _ in 0..<5 { model.receive(weather.forecast, for: weather.place!) }
        weather.hasFailed = false
        await model.check()
        #expect(center.added.count == 1)
    }

    @Test func aNotificationTheSystemDidNotTakeIsTriedAgain() async {
        center.isFull = true
        let model = model()
        await model.turnOn()
        #expect(center.added.isEmpty)
        center.isFull = false
        await model.check()
        #expect(center.added.count == 1)
    }

    @Test func mutingReachesWhatIsWaiting() async throws {
        let model = model()
        await model.turnOn()
        model.hasSound = false
        try await until { center.added.count == 2 }
        #expect(center.added.map(\.hasSound) == [true, false])
        #expect(center.added[0].id == center.added[1].id)
        #expect(self.model().hasSound == false)
    }

    /// The likeliest moment to switch the sound off is just after a croak.
    @Test func mutingAfterANoticeDoesNotRepeatIt() async throws {
        let model = model()
        await model.turnOn()
        #expect(center.added.map(\.delay) == [30 * 60])
        weather.now += 35 * 60
        let asked = weather.asked
        model.hasSound = false
        try await until { weather.asked > asked }
        await model.check()
        #expect(center.added.count == 1)
    }

    @Test func mutingWhileForecastsArriveLosesNothing() async throws {
        weather.made = rain(at: 2, 5, 8)
        let model = model()
        await model.turnOn()
        center.slowness = .milliseconds(30)
        weather.made = rain(at: 2, 5, 9)
        model.receive(weather.forecast, for: weather.place!)
        try await Task.sleep(for: .milliseconds(10))
        model.hasSound = false
        weather.made = rain(at: 2, 5, 10)
        model.receive(weather.forecast, for: weather.place!)
        try await Task.sleep(for: .milliseconds(400))
        await model.check()
        #expect(center.waiting.count == 3)
        #expect(center.waiting.values.allSatisfy { !$0.hasSound })
    }

    @Test func whatTheSystemTookIsNotRepeatedWhenItRefusesTheRest() async {
        weather.made = rain(at: 1, 4)
        center.room = 1
        let model = model()
        await model.turnOn()
        #expect(center.added.count == 1)
        center.room = .max
        await model.check()
        #expect(center.added.count == 2)
        #expect(Set(center.added.map(\.id)).count == 2)
    }

    /// Rain and wind begin together, twice.
    @Test func whatComesAtTheSameMomentCroaksOnce() async {
        weather.made = rain(at: 1, 4, gust: 30)
        await model().turnOn()
        #expect(center.added.count == 4)
        let moments = Dictionary(grouping: center.added, by: \.delay)
        #expect(Set(moments.keys) == [0, 2.5 * 3600])
        #expect(moments.values.allSatisfy { $0.count { $0.hasSound } == 1 })
    }

    @Test func aNoticeTheSystemRefusedDoesNotTakeTheCroakWithIt() async {
        weather.made = rain(at: 1, gust: 30)
        center.failures = 1
        await model().turnOn()
        #expect(center.added.map(\.hasSound) == [true])
    }

    @Test func aNoticeThatIsNoLongerTrueIsTakenFromTheSystem() async {
        let model = model()
        await model.turnOn()
        #expect(center.waiting.count == 1)
        weather.made = rain()
        await model.check()
        #expect(center.waiting.isEmpty)
    }

    @Test func aNoticeAboutWeatherThatIsOverIsCleared() async {
        weather.made = rain(at: 2)
        let model = model()
        await model.turnOn()
        weather.now += 4 * 3600
        await model.check()
        #expect(center.removedShown == center.added.map(\.id))
    }

    @Test func anOlderForecastFromAnotherWindowChangesNothing() async throws {
        let model = model()
        weather.made = rain()
        let old = weather.forecast
        weather.now += 60
        weather.made = rain(at: 3)
        await model.turnOn()
        #expect(center.waiting.count == 1)
        model.receive(old, for: weather.place!)
        await model.check()
        try await Task.sleep(for: .milliseconds(50))
        #expect(center.waiting.count == 1 && center.removedWaiting.isEmpty)
    }

    /// The last place goes, or another becomes the first and there is no connection.
    @Test(arguments: [false, true])
    func aNoticeForAPlaceThatIsGoneIsTakenBack(hasNext: Bool) async throws {
        let model = model(), old = weather.place
        await model.turnOn()
        #expect(center.waiting.count == 1)
        weather.hasFailed = true
        await model.check()
        #expect(center.waiting.count == 1)
        weather.place = hasNext ? place("Oslo", id: 2, latitude: 59) : nil
        await model.check()
        #expect(center.waiting.isEmpty)
        // Undone.
        weather.hasFailed = false
        weather.place = old
        await model.check()
        #expect(center.waiting.count == 1)
    }

    /// Its time came just before the place changed: it was shown, and is no news when the place comes back.
    @Test func aNoticeThatWasShownIsNotShownAgainForTheSamePlace() async {
        let model = model(), old = weather.place
        await model.turnOn()
        weather.now += 35 * 60
        weather.place = nil
        await model.check()
        weather.place = old
        await model.check()
        #expect(center.added.count == 1)
    }

    // MARK: Off and on again

    @Test func offAndOnDoesNotRepeatWhatWasShown() async {
        let model = model()
        await model.turnOn()
        weather.now += 35 * 60
        model.turnOff()
        await model.turnOn()
        #expect(center.added.count == 1)
    }

    @Test func offAndOnBringsBackWhatWaited() async {
        let model = model()
        await model.turnOn()
        model.turnOff()
        #expect(center.waiting.isEmpty)
        await model.turnOn()
        #expect(center.waiting.count == 1)
    }

    @Test func turnedOffWhileNotificationsAreHandedOver() async throws {
        center.isAddHeld = true
        let model = model()
        let turning = Task { await model.turnOn() }
        try await until { center.isAdding }
        model.turnOff()
        center.releaseAdd()
        await turning.value
        #expect(center.waiting.isEmpty)
    }

    /// Its time came while notifications were refused, so nobody has seen it.
    @Test func whatCouldNotBeShownIsShownOnceItIsAllowed() async {
        let model = model()
        await model.turnOn()
        center.answer = .refused
        await model.review()
        #expect(center.waiting.isEmpty)
        weather.now += 40 * 60
        center.answer = .allowed
        await model.review()
        #expect(center.added.map(\.delay) == [30 * 60, 0])
    }

    // MARK: Travelling

    @Test func theCurrentLocationMovesToAnotherTown() async throws {
        func here(_ latitude: Double, _ longitude: Double) throws -> Place {
            Place(
                kind: .here(near: nil),
                coordinate: try #require(Coordinate(latitude: latitude, longitude: longitude)))
        }
        weather.place = try here(50.09, 14.42)
        weather.made = rain(at: 2, 3)
        let model = model()
        await model.turnOn()
        let first = try #require(center.added.first)
        weather.place = try here(49.83, 18.28)
        name.text = "Ostrava"
        await model.check()
        #expect(center.waiting.values.map(\.title) == ["Ostrava"])
        #expect(center.removedWaiting == [first.id])
        // A short way on, the weather is the same and only the name changes.
        weather.place = try here(49.85, 18.30)
        name.text = "Slezská Ostrava"
        await model.check()
        #expect(center.waiting.values.map(\.title) == ["Slezská Ostrava"])
    }

    @Test func officialWarningsCarryTheirLink() async throws {
        weather.place = place("Longyearbyen", id: 3, latitude: 78.22)
        await model().turnOn()
        let message = try #require(center.added.first { $0.link?.scheme == "https" })
        #expect(message.body == "Sample warning: strong wind\nSample region\nSample Weather Service")
        #expect(message.link?.absoluteString == "https://example.com/sample-warning")
        #expect(message.delay == 0)
    }

    @Test func everyOtherAlertLeadsToItsPlace() async throws {
        await model().turnOn()
        let link = try #require(center.added.first?.link)
        #expect(PlaceLink(link) == PlaceLink(place: try #require(weather.place).id))
    }

    @Test func theSampleComesAfterFiveSeconds() async throws {
        let model = model()
        // In the morning the rain of the evening is still too far away.
        weather.now = weather.now.addingTimeInterval(-15 * 3600)
        await model.turnOn()
        #expect(center.added.isEmpty)
        await model.sendSample()
        #expect(center.added.map(\.delay) == [5])
    }

    @Test func theNoteSaysWhichPlace() {
        let model = model()
        #expect(model.note == "For Praha.")
        weather.place = Place(kind: .here(near: nil), coordinate: weather.place!.coordinate)
        #expect(model.note.hasPrefix("For the last place where the app found you."))
        weather.place = nil
        #expect(model.note == "Add a place to get alerts.")
    }

    // MARK: Background

    @Test func aRunGetsLessThanTheSystemAllows() {
        #expect(BackgroundCheck.limit == .seconds(25))
    }

    @Test func aRunAsksForTheNextOneFirst() async throws {
        defaults.set(true, forKey: "alertsOn")
        weather.isHeld = true
        let model = model()
        let run = Task { await model.runInBackground() }
        try await until { weather.asked == 1 }
        #expect(refresh.asked == 1)
        weather.release()
        await run.value
    }

    @Test func aRunAsksForTheNextOneEvenWhenItFails() async {
        defaults.set(true, forKey: "alertsOn")
        weather.hasFailed = true
        await model().runInBackground()
        #expect(refresh.asked == 1 && weather.asked == 1)
        #expect(center.added.isEmpty)
    }

    @Test(.timeLimit(.minutes(1))) func aRunEndsWhenItsTimeIsUp() async {
        defaults.set(true, forKey: "alertsOn")
        weather.isHeld = true
        await model().runInBackground(within: .milliseconds(50))
        #expect(refresh.asked == 1 && weather.asked == 1)
        weather.release()
    }

    /// The system cancels the run when it wants the time back. The late answer then changes nothing.
    @Test(.timeLimit(.minutes(1))) func aRunEndsWhenTheSystemSaysSo() async throws {
        defaults.set(true, forKey: "alertsOn")
        weather.isHeld = true
        let model = model()
        let run = Task { await model.runInBackground() }
        try await until { weather.asked == 1 }
        run.cancel()
        await run.value
        weather.release()
        try await Task.sleep(for: .milliseconds(50))
        #expect(center.added.isEmpty)
        #expect(refresh.asked == 1)
    }
}

@MainActor
private final class FakeCenter: AlertCenter {
    var answer = AlertPermission.allowed
    var isHeld = false
    var isFull = false
    /// How many more it takes.
    var room = Int.max
    /// How many it refuses before it takes one.
    var failures = 0
    var slowness = Duration.zero
    var isAddHeld = false
    private(set) var isAdding = false
    private(set) var waiting: [String: AlertMessage] = [:]
    private(set) var removedShown: [String] = []
    private var adder: CheckedContinuation<Void, Never>?
    private(set) var asked = 0
    private(set) var added: [AlertMessage] = []
    private(set) var removedWaiting: [String] = []
    private var waiter: CheckedContinuation<Void, Never>?

    func permission() async -> AlertPermission { answer }

    func ask() async -> Bool {
        asked += 1
        if isHeld { await withCheckedContinuation { waiter = $0 } }
        return answer == .allowed
    }

    func release() {
        waiter?.resume()
        waiter = nil
    }

    func add(_ message: AlertMessage) async throws {
        try? await Task.sleep(for: slowness)
        if isAddHeld {
            isAdding = true
            await withCheckedContinuation { adder = $0 }
        }
        if failures > 0 {
            failures -= 1
            throw CancellationError()
        }
        if isFull || room == 0 { throw CancellationError() }
        room -= 1
        added.append(message)
        waiting[message.id] = message
    }

    func releaseAdd() {
        isAddHeld = false
        adder?.resume()
        adder = nil
    }

    func removeWaiting(_ ids: [String]) {
        removedWaiting += ids
        for id in ids { waiting[id] = nil }
    }

    func removeShown(_ ids: [String]) { removedShown += ids }
}

@MainActor
private final class FakeRefresh: BackgroundRefresh {
    private(set) var asked = 0
    private(set) var stopped = 0

    func askForNext() { asked += 1 }
    func stop() { stopped += 1 }
}

@MainActor
private final class FakeName {
    var text = "Praha"
}

/// The sample weather of 10 June 2026 at 16:30 in Prague, with rain from 18:00 on.
@MainActor
private final class FakeWeather {
    var now = Date(timeIntervalSince1970: 1_781_101_800)
    var place: Place? = AlertsModelTests.place("Prague", id: 1)
    var hasFailed = false
    var isHeld = false
    private(set) var asked = 0
    private var waiter: CheckedContinuation<Void, Never>?

    /// In place of the sample hours.
    var made: [HourForecast]?

    var forecast: Forecast {
        let sample = Forecast.sample(at: place!.coordinate, date: now)
        guard let made else { return sample }
        return Forecast(
            place: sample.place, fetchedAt: now, current: sample.current,
            hours: Expiring(made, expires: now.addingTimeInterval(24 * 3600)), days: sample.days,
            warnings: sample.warnings)
    }

    func answer() async throws -> Forecast {
        asked += 1
        // Keeps going when cancelled, as the provider does.
        if isHeld { await withCheckedContinuation { waiter = $0 } }
        if hasFailed { throw ForecastError.offline }
        return forecast
    }

    func release() {
        waiter?.resume()
        waiter = nil
    }
}

extension AlertsModelTests {
    /// Dry hours from 16:00 on, with a millimetre of rain in the given ones, and gusts.
    fileprivate func rain(at wet: Int..., gust: Double? = nil) -> [HourForecast] {
        (0..<30).map { index in
            let isWet = wet.contains(index)
            return HourForecast(
                date: Date(timeIntervalSince1970: 1_781_100_000 + Double(index) * 3600),
                condition: isWet ? .rain : .cloudy, symbolName: "cloud", isDaylight: true, temperature: 15,
                feelsLike: 15, dewPoint: 8, precipitation: isWet ? .rain : .none,
                precipitationChance: isWet ? 0.9 : 0, precipitationAmount: isWet ? 1 : 0, snowfall: 0, humidity: 0.7,
                pressure: 1010, cloudCover: 1, visibility: 10_000, uvIndex: 1,
                wind: Wind(speed: 2, gust: isWet ? gust : nil, direction: 90))
        }
    }

    fileprivate static func place(_ name: String, id: Int, latitude: Double = 50.09) -> Place {
        Place(town: Town(
            id: id, name: name, czechName: nil, region: nil, czechRegion: nil, countryCode: "",
            latitude: latitude, longitude: 14.42, timeZoneIdentifier: "Europe/Prague", population: 0))!
    }

    fileprivate func place(_ name: String, id: Int, latitude: Double = 50.09) -> Place {
        Self.place(name, id: id, latitude: latitude)
    }
}

@MainActor
private func until(_ isTrue: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let end = ContinuousClock.now + .seconds(5)
    while !isTrue() {
        try #require(ContinuousClock.now < end, "It never happened", sourceLocation: sourceLocation)
        try await Task.sleep(for: .milliseconds(5))
    }
}
