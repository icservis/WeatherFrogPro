import Foundation
import Observation
import WeatherFrogKit

/// A drive from one place to another and the weather on its way. Three rules hold here:
/// only the newest question for a road counts, another time of leaving asks nothing, and weather that runs out is
/// asked for again only while somebody can see it.
///
/// All of it is in memory only, as the road belongs to the map service.
@MainActor @Observable
final class RoadModel {
    private struct Ends: Equatable {
        let from, to: RoadEnd
    }

    /// A try that fails at once would otherwise not be seen.
    private static let leastTry: Duration = .seconds(0.6)

    /// With both ends set the road is looked for by itself, unless they are those of the drive that is there.
    var from: RoadEnd? = .here { didSet { look() } }
    var to: RoadEnd? { didSet { look() } }
    private(set) var search = RoadSearch.resting
    /// Stays while other ends are chosen, until another road has been found.
    private(set) var drive: RoadDrive?

    /// How closely somebody is looking at the page. Set it also after the computer wakes up, even to the same value.
    var attention = Attention.hidden {
        didSet {
            guard attention != .hidden else { return }
            // Not when the person only turns to another window.
            let isSeenAgain = attention == .front || oldValue != .front
            switch search {
            // The app went out of sight while it looked for the device, which ended the looking. Or the computer woke
            // up before its network did.
            case .noLocation(.cancelled) where isSeenAgain, .failed(.offline) where isSeenAgain: look()
            default: break
            }
            publish(isSeenAgain: isSeenAgain)
        }
    }

    @ObservationIgnored private let roads: any RoadSource
    @ObservationIgnored private let weather: RoadWeather
    @ObservationIgnored private let towns: TownList?
    @ObservationIgnored private let credit: CreditModel
    @ObservationIgnored private let locate: () async -> Result<Place, LocationFailure>
    @ObservationIgnored private let now: () -> Date

    @ObservationIgnored private var knowledge: RoadKnowledge?
    /// The ends of the drive that is there.
    @ObservationIgnored private var found: Ends?
    /// When "My location" was looked for, if one of them is that.
    @ObservationIgnored private var located: Date?
    /// The ends that were looked for last.
    @ObservationIgnored private var sought: Ends?
    /// When a person wants to leave, or `nil` for now. It holds for the next road too.
    @ObservationIgnored private var wish: Date?
    /// `nil` when no road is looked for.
    @ObservationIgnored private var lookTask: Task<Void, Never>?
    @ObservationIgnored private var askTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var timer: Task<Void, Never>?

    /// - Parameters:
    ///   - locate: finds where the person is, and may ask for the permission.
    ///   - now: the real time. That of the app's clock follows from it.
    init(
        roads: any RoadSource, weather: RoadWeather, towns: TownList?, credit: CreditModel,
        locate: @escaping () async -> Result<Place, LocationFailure>, now: @escaping () -> Date = { .now }
    ) {
        self.roads = roads
        self.weather = weather
        self.towns = towns
        self.credit = credit
        self.locate = locate
        self.now = now
    }

    /// The page should call `end()`, but a window can go in more ways than one.
    deinit {
        lookTask?.cancel()
        for task in askTasks.values { task.cancel() }
        timer?.cancel()
    }

    /// "Try again" after `noLocation` and `failed`.
    func findAgain() {
        switch search {
        case .noLocation, .failed: look(askingNow: true)
        case .resting, .locating, .finding: break
        }
    }

    /// The location was barred, and the person has changed that in the system's settings.
    /// - Parameter isAllowed: answers the tap that found the way barred. Otherwise the system has yet to ask, which it
    ///   may do only after another tap.
    func locationIsOpen(isAllowed: Bool) {
        switch search {
        case .noLocation(.denied), .noLocation(.restricted), .noLocation(.switchedOff):
            if isAllowed { findAgain() } else { search = .noLocation(.notAsked) }
        default: break
        }
    }

    /// The same as `findAgain` for the stops without weather.
    func askAgain() {
        guard let drive else { return }
        let failed = drive.stops.filter { if case .failed = $0.weather { true } else { false } }
        ask(failed.map(\.stop), askingNow: true)
        publish()
    }

    func read(_ stop: RoadStop.ID) {
        knowledge?.read(stop)
        publish()
    }

    /// Held within `drive.leaving`. A time that is over means now, which then goes on with the clock.
    func leave(at date: Date) {
        wish = date
        if let range = drive?.leaving { wish = date > range.lowerBound ? min(date, range.upperBound) : nil }
        publish()
    }

    /// Other ends were chosen and given up. Without a drive only the looking ends.
    func goBack() {
        if let found { (from, to) = (found.from, found.to) }
        // Also what the two have begun, which has not had its turn yet.
        stopLooking()
        search = .resting
    }

    /// The page closes.
    func end() {
        forgetRoad()
        drive = nil
        wish = nil
        from = .here
        to = nil
    }

    // MARK: The road

    private func look(askingNow: Bool = false) {
        let ends = from.flatMap { from in to.map { Ends(from: from, to: $0) } }
        if lookTask != nil, ends == sought { return }
        stopLooking()
        guard let ends, ends != found || isHereOld(in: ends) else {
            search = .resting
            return
        }
        sought = ends
        search = ends.from == .here || ends.to == .here ? .locating : .finding
        lookTask = find(ends, askingNow: askingNow)
    }

    /// "My location" is somewhere else after a while, though it is chosen by the same name.
    private func isHereOld(in ends: Ends) -> Bool {
        guard ends.from == .here || ends.to == .here, let located else { return false }
        return !(0..<PlaceBook.hereLifetime).contains(now().timeIntervalSince(located))
    }

    private func stopLooking() {
        lookTask?.cancel()
        lookTask = nil
    }

    /// Whoever cancels it has already put something else on screen, so then it changes nothing.
    ///
    /// It holds no model while it waits, or one that nobody has any more would live on and ask for weather.
    private func find(_ ends: Ends, askingNow: Bool) -> Task<Void, Never> {
        Task { [weak self, roads, towns, locate] in
            let start = ContinuousClock.now
            @MainActor func fail(_ reason: RoadSearch) async {
                if askingNow { try? await Task.sleep(until: start + Self.leastTry) }
                guard !Task.isCancelled else { return }
                self?.lookTask = nil
                self?.search = reason
            }

            var places: [Place] = []
            for end in [ends.from, ends.to] {
                guard !Task.isCancelled else { return }
                switch end {
                case .place(let place): places.append(place)
                case .here:
                    switch await locate() {
                    case .success(let place): places.append(place)
                    case .failure(let failure): return await fail(.noLocation(failure))
                    }
                }
            }
            guard !Task.isCancelled else { return }
            let (from, to) = (places[0], places[1])
            guard from.coordinate != to.coordinate else { return await fail(.failed(.noRoad)) }
            guard let located = self?.now(), self?.keepsDrive(ends, from: from, to: to) == false,
                  let leaving = self?.startFinding() else { return }

            let road: Road
            do throws(RoadError) {
                road = try await roads.road(from: from.coordinate, to: to.coordinate, leaving: leaving)
            } catch {
                return await fail(.failed(error))
            }
            let stops = await road.stops(startZone: from.timeZone, endZone: to.timeZone, towns: towns)
            guard !Task.isCancelled, let self else { return }

            forgetRoad()
            (found, self.located) = (ends, located)
            knowledge = RoadKnowledge(from: from, to: to, road: road, stops: stops)
            search = .resting
            ask(stops, askingNow: askingNow)
            publish()
        }
    }

    /// One is still where the drive that is there begins or ends.
    private func keepsDrive(_ ends: Ends, from: Place, to: Place) -> Bool {
        guard ends == found, let knowledge, knowledge.from.coordinate == from.coordinate,
              knowledge.to.coordinate == to.coordinate else { return false }
        (lookTask, search, located) = (nil, .resting, now())
        return true
    }

    /// When one would leave, for the map service.
    private func startFinding() -> Date {
        search = .finding
        let soonest = RoadKnowledge.soonest(at: now())
        return max(wish ?? soonest, soonest)
    }

    private func forgetRoad() {
        stopLooking()
        for task in askTasks.values { task.cancel() }
        askTasks = [:]
        timer?.cancel()
        knowledge = nil
        found = nil
    }

    // MARK: The weather

    /// Call `publish()` after it.
    private func ask(_ stops: [RoadStop], askingNow: Bool) {
        guard !stops.isEmpty, knowledge != nil else { return }
        knowledge?.ask(stops, at: now(), isQuiet: !askingNow)
        credit.load()
        let id = UUID()
        askTasks[id] = Task { [weak self, weather] in
            let start = ContinuousClock.now
            for await answer in await weather.answers(for: stops, askingNow: askingNow) {
                if askingNow, case .failure = answer.result { try? await Task.sleep(until: start + Self.leastTry) }
                // Cancelled when the road is gone, whose stops have the same numbers as those of the next.
                guard !Task.isCancelled, let self else { return }
                knowledge?.receive(answer.result, for: answer.stop, at: now())
                publish()
            }
            guard !Task.isCancelled else { return }
            self?.askTasks[id] = nil
        }
    }

    /// Works out the drive again. Also while nobody is looking, because an expired number has to go even from a hidden
    /// window.
    ///
    /// If somebody is looking it first asks for what has run out. Not only when the timer says so: the drive may be
    /// worked out a moment before it, and warnings that ran out would go although they are about to be asked for.
    private func publish(isSeenAgain: Bool = false) {
        guard knowledge != nil else { return }
        let now = now()
        knowledge?.attention = attention
        if let due = knowledge?.due(at: now, isSeenAgain: isSeenAgain) { ask(due, askingNow: false) }
        let newDrive = knowledge?.drive(leaving: wish, at: now)
        if newDrive != drive { drive = newDrive }

        timer?.cancel()
        guard let wake = knowledge?.nextChange(after: now) else { return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wake.timeIntervalSince(now)))
            guard !Task.isCancelled else { return }
            self?.publish()
        }
    }
}
