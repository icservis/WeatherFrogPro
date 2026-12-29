import Foundation

/// Asks for the weather at the stops of a road, and keeps the answers in memory only.
///
/// Apart from `ForecastProvider`, so that a drive neither fills the store with places on a road nor stops the weather
/// of the page when the service refuses.
public actor RoadWeather {
    public struct Answer: Sendable {
        public let stop: RoadStop.ID
        public let result: Result<Forecast, ForecastError>
    }

    private typealias Load = Task<Result<Forecast, ForecastError>, Never>

    private static let mostAtOnce = 3
    private static let pauseLength: TimeInterval = 60
    /// Warnings may arrive almost expired, which must not turn into a stream of calls.
    private static let minimumInterval: TimeInterval = 60

    private let source: any WeatherSource
    private let known: @Sendable (Coordinate) async -> Forecast?
    private let now: @Sendable () -> Date
    private let patience: Duration

    private var kept: [Coordinate: Forecast] = [:]
    private var loads: [Coordinate: Load] = [:]
    /// Those who wait for a free place. Whichever question ends wakes all of them.
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var pause: (dates: Range<Date>, error: ForecastError)?

    /// - Parameter known: what the app has already for a place. It must not ask the service.
    public init(
        source: any WeatherSource, known: @escaping @Sendable (Coordinate) async -> Forecast?,
        now: @escaping @Sendable () -> Date
    ) {
        // WeatherKit itself was seen to take 30 seconds to say that it refuses, and its own reason is the better one.
        self.init(source: source, known: known, now: now, patience: .seconds(45))
    }

    /// - Parameter patience: so long a question may take. One that never ended would keep its place for ever.
    ///   After it the place is free, even if the source goes on with the old question.
    init(
        source: any WeatherSource, known: @escaping @Sendable (Coordinate) async -> Forecast?,
        now: @escaping @Sendable () -> Date, patience: Duration
    ) {
        self.source = source
        self.known = known
        self.now = now
        self.patience = patience
    }

    /// One answer for each stop, as it comes: first those that are known already. When the service cannot be reached
    /// or refuses, the stops that are left get that error without being asked.
    ///
    /// A forecast whose warnings have run out is asked for again, as they live much shorter than the hours. Its hours
    /// are the answer when that fails.
    ///
    /// Whoever stops listening stops the asking. What is under way then is finished and kept: it is counted already.
    /// - Parameter askingNow: a person asked, so the pause after a refusal does not apply.
    public func answers(for stops: [RoadStop], askingNow: Bool) -> AsyncStream<Answer> {
        AsyncStream { continuation in
            let task = Task {
                await ask(stops, askingNow: askingNow) { continuation.yield($0) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func ask(_ stops: [RoadStop], askingNow: Bool, tell: (Answer) -> Void) async {
        // Two stops of a short road may share a place.
        let ids = Dictionary(grouping: stops, by: \.coordinate).mapValues { $0.map(\.id) }
        func tellAll(at place: Coordinate, _ result: Result<Forecast, ForecastError>) {
            for id in ids[place] ?? [] { tell(Answer(stop: id, result: result)) }
        }

        kept = kept.filter { $0.value.hasHours(at: now()) }
        var seen: Set<Coordinate> = []
        var left: [Coordinate] = []
        var spare: [Coordinate: Forecast] = [:]
        for place in stops.map(\.coordinate) where seen.insert(place).inserted {
            let forecast = await knownForecast(at: place)
            if let forecast, isEnough(forecast) {
                tellAll(at: place, .success(forecast))
            } else {
                left.append(place)
                spare[place] = forecast
            }
        }
        func tellFailure(at place: Coordinate, _ error: ForecastError) {
            let rest = spare[place]?.unexpired(at: now()).flatMap { $0.hours == nil ? nil : $0 }
            tellAll(at: place, rest.map(Result.success) ?? .failure(error))
        }

        await withTaskGroup(of: (Coordinate, Result<Forecast, ForecastError>).self) { group in
            var next = left.makeIterator()
            func askNext(_ group: inout TaskGroup<(Coordinate, Result<Forecast, ForecastError>)>) {
                guard !Task.isCancelled, let place = next.next() else { return }
                group.addTask { (place, await self.forecast(at: place, askingNow: askingNow)) }
            }
            for _ in 0..<Self.mostAtOnce { askNext(&group) }
            while let (place, result) = await group.next() {
                switch result {
                case .success: tellAll(at: place, result)
                case .failure(let error):
                    tellFailure(at: place, error)
                    if error.endsTheAsking {
                        while let place = next.next() { tellFailure(at: place, error) }
                    }
                }
                askNext(&group)
            }
        }
    }

    /// The newer of what the app has and what is kept here, if its hours have not expired.
    private func knownForecast(at place: Coordinate) async -> Forecast? {
        let forecast = await known(place)?.unexpired(at: now())
        return Forecast.newestWithHours(of: [forecast, keptForecast(at: place)].compactMap(\.self))
    }

    private func keptForecast(at place: Coordinate) -> Forecast? {
        let forecast = kept[place]?.unexpired(at: now())
        return forecast?.hours == nil ? nil : forecast
    }

    /// Whether nothing is gained by asking. Where there is no warning service, the hours are all there is.
    private func isEnough(_ forecast: Forecast) -> Bool {
        let now = now()
        return forecast.warnings?.isExpired(at: now) == false
            || kept[forecast.place]?.warnings?.value.coverage == .unsupported
            || (0..<Self.minimumInterval).contains(now.timeIntervalSince(forecast.fetchedAt))
    }

    private func forecast(at place: Coordinate, askingNow: Bool) async -> Result<Forecast, ForecastError> {
        // No `await` between the last look at the running loads and the start of one, or two callers could both start.
        while true {
            if let running = loads[place] { return await running.value }
            guard !Task.isCancelled else { return .failure(.cancelled) }
            if let forecast = keptForecast(at: place), isEnough(forecast) { return .success(forecast) }
            if !askingNow, let pause, pause.dates.contains(now()) { return .failure(pause.error) }
            // Only the questions of another drive can fill the places.
            guard loads.count >= Self.mostAtOnce else { break }
            await withCheckedContinuation { waiting.append($0) }
        }
        // Its own task, so that whoever goes away does not take the answer from the others.
        let task = Load {
            let result = await self.loadInTime(place)
            self.loads[place] = nil
            for one in self.waiting { one.resume() }
            self.waiting = []
            return result
        }
        loads[place] = task
        return await task.value
    }

    /// Not a task group, which would wait for a question that does not heed being cancelled.
    private func loadInTime(_ place: Coordinate) async -> Result<Forecast, ForecastError> {
        let (results, first) = AsyncStream.makeStream(of: Result<Forecast, ForecastError>.self)
        let question = Task { first.yield(await load(place)) }
        let limit = Task {
            // Not counted while the computer sleeps.
            try await Task.sleep(for: patience, clock: .suspending)
            first.yield(.failure(.unavailable(detail: "No answer within \(patience)")))
        }
        defer {
            question.cancel()
            limit.cancel()
        }
        for await result in results { return result }
        return .failure(.cancelled)
    }

    private func load(_ place: Coordinate) async -> Result<Forecast, ForecastError> {
        let pauseBefore = pause?.dates
        do throws(ForecastError) {
            let fresh = try await source.forecast(at: place)
            // An answer to a question from before a refusal says nothing about the time after it.
            if pause?.dates == pauseBefore { pause = nil }
            guard let forecast = fresh.unexpired(at: now()) else {
                throw .unavailable(detail: "The forecast had already expired when it arrived")
            }
            kept[place] = forecast
            return .success(forecast)
        } catch {
            if case .notPermitted = error {
                let start = now()
                // A range, so that a clock that is set back does not stretch the pause.
                pause = (start..<start.addingTimeInterval(Self.pauseLength), error)
            }
            if error != .cancelled { error.note() }
            return .failure(error)
        }
    }
}

extension ForecastError {
    /// It would be the same at every other place.
    fileprivate var endsTheAsking: Bool {
        switch self {
        case .offline, .notPermitted: true
        case .cancelled, .unavailable: false
        }
    }
}
