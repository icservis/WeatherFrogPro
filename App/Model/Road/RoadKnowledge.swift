import Foundation
import WeatherFrogKit

/// All that is known of a road that was found and of the weather on it, and what the page tells of it at a moment.
/// It asks nothing and has no clock of its own: `now` is the real time, by which weather expires.
struct RoadKnowledge {
    private static let step: TimeInterval = 5 * 60
    /// How far the service usually looks ahead. Taken for granted until the first stop has its hours.
    private static let usualReach: TimeInterval = 10 * 24 * 60 * 60
    private static let noHour = ForecastError.unavailable(detail: "the forecast has no hour for the arrival")
    private static let noHours = ForecastError.unavailable(detail: "the forecast has no hours")
    private static let expired = ForecastError.unavailable(detail: "the forecast has expired")

    let from: Place
    let to: Place
    /// How closely somebody is looking at the page.
    var attention = Attention.front
    private var trip: RoadTrip
    private var forecasts: [RoadStop.ID: Forecast] = [:]
    /// What came of the last try, for stops without hours.
    private var failures: [RoadStop.ID: ForecastError] = [:]
    /// The stops that are asked for now.
    private var awaited: Set<RoadStop.ID> = []
    private var lastAsk: [RoadStop.ID: Date] = [:]
    private var lastAnswer: [RoadStop.ID: Date] = [:]
    /// The stops that had a warning when it was last known.
    private var warned: Set<RoadStop.ID> = []
    /// The stop that a person picked.
    private var picked: RoadStop.ID?
    /// The stop to read until then.
    private var first: RoadStop.ID
    /// Kept while weather that has run out is asked for again, or the time that a person chose would jump.
    private var latest: Date?

    /// `nil` for a road without stops, which there is not.
    init?(from: Place, to: Place, road: Road, stops: [RoadStop]) {
        guard let start = stops.first else { return nil }
        self.from = from
        self.to = to
        trip = RoadTrip(road: road, stops: stops, leaving: .distantPast)
        first = start.id
    }

    var stops: [RoadStop] { trip.stops }

    /// The soonest one can leave: now, by the clock that the app shows, rounded up to five minutes.
    static func soonest(at now: Date) -> Date {
        let time = (now + AppClock.offset).timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (time / step).rounded(.up) * step)
    }

    // MARK: What happens

    /// - Parameter isQuiet: nobody asked for it. A failure stays on screen until the answer is there, or it would
    ///   change to the waiting sign and back with every try.
    mutating func ask(_ stops: [RoadStop], at now: Date, isQuiet: Bool = false) {
        for stop in stops {
            if !isQuiet || !hasFailed(stop) { failures[stop.id] = nil }
            awaited.insert(stop.id)
            lastAsk[stop.id] = now
        }
    }

    mutating func receive(_ result: Result<Forecast, ForecastError>, for stop: RoadStop.ID, at now: Date) {
        awaited.remove(stop)
        lastAnswer[stop] = now
        switch result {
        case .success(let forecast):
            // Without hours it may still have warnings.
            forecasts[stop] = forecast
            failures[stop] = forecast.hours == nil ? Self.noHours : nil
            if let report = forecast.warnings?.value {
                if report.warnings.isEmpty { warned.remove(stop) } else { warned.insert(stop) }
            }
        case .failure(let error):
            failures[stop] = error
        }
    }

    mutating func read(_ stop: RoadStop.ID) {
        if stops.contains(where: { $0.id == stop }) { picked = stop }
    }

    // MARK: What follows from it

    /// The stops whose hours have run out, and none twice within a minute: hours that arrive almost expired must not
    /// turn into a stream of calls. One that failed waits until a person comes back, unless only the network is
    /// missing. And those that had a warning, when it has run out. Warnings live for five minutes only and a road is up
    /// to twelve calls, so the others wait until a person comes back.
    /// - Parameter isSeenAgain: a person has just come back to the page.
    func due(at now: Date, isSeenAgain: Bool = false) -> [RoadStop] {
        stops.filter { stop in
            guard let last = lastTry(stop), let pace = pace(stop, at: now, isSeenAgain: isSeenAgain) else {
                return false
            }
            // A clock that was set back must not stretch the time.
            return !(0..<pace).contains(now.timeIntervalSince(last))
        }
    }

    /// Counted from the answer, or a question that took a minute would be followed by the next one at once.
    private func lastTry(_ stop: RoadStop) -> Date? {
        [lastAsk[stop.id], lastAnswer[stop.id]].compactMap(\.self).max()
    }

    /// How long after the last try a stop is asked for again, or `nil` when there is no reason to.
    private func pace(_ stop: RoadStop, at now: Date, isSeenAgain: Bool = false) -> TimeInterval? {
        guard attention != .hidden, !awaited.contains(stop.id) else { return nil }
        guard hasHours(stop, at: now) else {
            // A computer often wakes up before its network does. Without one nothing reaches the service, so trying
            // costs nothing.
            let isWorthATry = !hasFailed(stop) || isSeenAgain || failures[stop.id] == .offline
            return isWorthATry ? RefreshPolicy.retryInterval : nil
        }
        // None at all when they could not be renewed. Then they are tried again.
        let report = forecasts[stop.id]?.warnings
        guard report?.isExpired(at: now) != false, report?.value.coverage != .unsupported else { return nil }
        guard isSeenAgain || warned.contains(stop.id) else { return nil }
        // A window behind others may stand there all day. Until then their row goes, as on the page Today.
        return attention == .front ? RefreshPolicy.retryInterval : RefreshPolicy.visibleInterval
    }

    /// Asked for since its hours ran out, in vain. A failure from before that was about the warnings only.
    private func hasFailed(_ stop: RoadStop) -> Bool {
        guard failures[stop.id] != nil else { return false }
        guard let expiry = forecasts[stop.id]?.hours?.expires, let last = lastAsk[stop.id] else { return true }
        return last >= expiry
    }

    /// When something changes by itself, always later than `now`.
    func nextChange(after now: Date) -> Date? {
        var dates = [Self.soonest(at: now) - AppClock.offset + 1]
        for stop in stops {
            let forecast = forecasts[stop.id]
            dates += [forecast?.hours?.expires, forecast?.warnings?.expires].compactMap(\.self)
            if let pace = pace(stop, at: now), let last = lastTry(stop) { dates.append(last + pace) }
        }
        return dates.filter { $0 > now }.min()
    }

    /// - Parameter wish: when a person wants to leave, or `nil` for now.
    mutating func drive(leaving wish: Date?, at now: Date) -> RoadDrive {
        let range = leaving(at: now)
        trip.leaving = min(max(wish ?? range.lowerBound, range.lowerBound), range.upperBound)
        let readings = trip.readings(forecasts, at: now)
        let known = Dictionary(readings.map { ($0.id, $0) }) { first, _ in first }
        let told = stops.map { stop in
            let arrival = trip.arrival(at: stop.share)
            return RoadDrive.Stop(
                stop: stop, arrival: arrival,
                weather: known[stop.id].map(RoadDrive.Weather.known) ?? missing(stop, arrival: arrival, at: now))
        }
        let isAnswered = !told.contains { $0.weather == .onItsWay }
        // Stays where it is while weather is asked for again, and when there is none any more.
        if isAnswered, !readings.isEmpty { first = readings.first { $0.hazard != .dry }?.id ?? stops[0].id }
        return RoadDrive(
            from: from, to: to, trip: trip, stops: told, read: picked ?? first,
            summary: isAnswered ? RoadSummary(trip: trip, readings: readings) : nil,
            warnings: trip.warnings(forecasts, at: now),
            isRenewingWarnings: stops.contains { isRenewingWarnings(of: $0, at: now) }, leaving: range)
    }

    /// Once that has failed they are gone from the forecast, so the tries after it do not bring the row back each time.
    /// Nor do those of a page that is only visible, where they went long before.
    private func isRenewingWarnings(of stop: RoadStop, at now: Date) -> Bool {
        guard attention == .front, awaited.contains(stop.id), let report = forecasts[stop.id]?.warnings else {
            return false
        }
        return report.isExpired(at: now) && !report.value.warnings.isEmpty
    }

    private mutating func leaving(at now: Date) -> ClosedRange<Date> {
        let soonest = Self.soonest(at: now)
        if let found = trip.latestLeaving(forecasts, at: now) {
            let time = found.timeIntervalSinceReferenceDate
            latest = Date(timeIntervalSinceReferenceDate: (time / Self.step).rounded(.down) * Self.step)
        }
        return soonest...max(soonest, latest ?? soonest + Self.usualReach - trip.road.duration)
    }

    /// Why a stop has no reading.
    private func missing(_ stop: RoadStop, arrival: Date, at now: Date) -> RoadDrive.Weather {
        if hasHours(stop, at: now), let last = forecasts[stop.id]?.hours?.value.last {
            return arrival > last.date ? .tooFar : .failed(Self.noHour)
        }
        if awaited.contains(stop.id), failures[stop.id] == nil { return .onItsWay }
        return .failed(failures[stop.id] ?? Self.expired)
    }

    private func hasHours(_ stop: RoadStop, at now: Date) -> Bool {
        forecasts[stop.id]?.hasHours(at: now) ?? false
    }
}
