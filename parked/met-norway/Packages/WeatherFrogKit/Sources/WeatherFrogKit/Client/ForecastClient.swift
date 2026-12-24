import Foundation

/// Fetches forecasts and sun times from our proxy, through the store.
public actor ForecastClient {
    /// Used when `Expires` is missing or unreadable.
    static let defaultLifetime: TimeInterval = 30 * 60

    private typealias Load = Task<Result<StoredAnswer, ForecastError>, Never>

    /// The stored form of an answer, already checked to be decodable.
    private struct StoredAnswer: Sendable {
        let response: StoredResponse
        let isStale: Bool
    }

    private let baseURL: URL
    private let transport: any HTTPTransport
    private let store: ForecastStore
    private let now: @Sendable () -> Date
    private var inFlight: [ForecastEndpoint: (task: Load, callers: Int)] = [:]

    public init(
        baseURL: URL,
        store: ForecastStore,
        transport: any HTTPTransport = URLSessionTransport(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.baseURL = baseURL
        self.store = store
        self.transport = transport
        self.now = now
    }

    public func forecast(at place: Coordinate) async throws(ForecastError) -> Fetched<Forecast> {
        try await fetch(.forecast(place)) { try Forecast(data: $0) }
    }

    public func sunTimes(
        at place: Coordinate, on day: CalendarDay, offset: UTCOffset
    ) async throws(ForecastError) -> Fetched<SunTimes> {
        try await fetch(.sun(place, day, offset)) { try SunTimes(data: $0) }
    }

    /// How many callers are waiting for the running request. For tests.
    func callers(waitingFor endpoint: ForecastEndpoint) -> Int {
        inFlight[endpoint]?.callers ?? 0
    }

    /// Callers for the same endpoint share one load. The load is its own task,
    /// so a cancelled caller does not cancel it for the others.
    private func fetch<Value: Sendable>(
        _ endpoint: ForecastEndpoint,
        decode: @escaping @Sendable (Data) throws -> Value
    ) async throws(ForecastError) -> Fetched<Value> {
        let task: Load
        if let running = inFlight[endpoint] {
            inFlight[endpoint]?.callers += 1
            task = running.task
        } else {
            task = Load {
                let result = await self.load(endpoint) { (try? decode($0)) != nil }
                self.inFlight[endpoint] = nil
                return result
            }
            inFlight[endpoint] = (task, 1)
        }

        let answer = try await task.value.get()
        guard let value = try? decode(answer.response.body) else { throw .unreadableAnswer }
        return Fetched(
            value: value,
            isStale: answer.isStale,
            fetchedAt: answer.response.savedAt,
            expires: answer.response.expires)
    }

    private func load(
        _ endpoint: ForecastEndpoint,
        isReadable: @Sendable (Data) -> Bool
    ) async -> Result<StoredAnswer, ForecastError> {
        let key = endpoint.cacheKey
        // A stored body that no longer decodes counts as nothing stored.
        let stored = await store.response(for: key).flatMap { isReadable($0.body) ? $0 : nil }

        if let stored, now() < stored.expires {
            return .success(StoredAnswer(response: stored, isStale: stored.isStale))
        }

        /// Any failure falls back to the older answer, if there is one.
        func failed(_ error: ForecastError) -> Result<StoredAnswer, ForecastError> {
            if let stored {
                .success(StoredAnswer(response: stored, isStale: true))
            } else {
                .failure(error)
            }
        }

        guard let url = endpoint.url(base: baseURL) else {
            return failed(.rejected(status: 0, message: "Unusable base URL"))
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        if let lastModified = stored?.lastModified {
            request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since")
        }

        let response: TransportResponse
        do {
            response = try await transport.send(request)
        } catch {
            return failed(.offline)
        }

        let received = now()
        let expires = response.header("Expires").flatMap(HTTPDate.parse)
            ?? received.addingTimeInterval(Self.defaultLifetime)
        let isStale = response.header("X-Forecast-Stale") == "1"

        let updated: StoredResponse
        switch response.status {
        case 200:
            guard isReadable(response.body) else { return failed(.unreadableAnswer) }
            updated = StoredResponse(
                body: response.body,
                savedAt: received,
                expires: expires,
                lastModified: response.header("Last-Modified"),
                isStale: isStale)
        case 304:
            guard let stored else { return .failure(.unreadableAnswer) }
            updated = StoredResponse(
                body: stored.body,
                savedAt: received,
                expires: expires,
                lastModified: response.header("Last-Modified") ?? stored.lastModified,
                isStale: isStale)
        default:
            return failed(Self.error(for: response, at: received))
        }

        await store.save(updated, for: key)
        return .success(StoredAnswer(response: updated, isStale: updated.isStale))
    }

    private static func error(for response: TransportResponse, at date: Date) -> ForecastError {
        let retryAt = response.header("Retry-After").flatMap { text in
            if let seconds = Int(text), seconds >= 0 {
                date.addingTimeInterval(TimeInterval(seconds))
            } else {
                HTTPDate.parse(text)
            }
        }
        switch response.status {
        case 429:
            return .throttled(retryAt: retryAt)
        case 503 where response.header("Retry-After") != nil:
            return .throttled(retryAt: retryAt)
        case 500...599:
            return .serverFailure(status: response.status)
        case 400...499:
            struct Body: Decodable { let error: String }
            let message = (try? JSONDecoder().decode(Body.self, from: response.body))?.error
            return .rejected(status: response.status, message: message)
        default:
            return .unreadableAnswer
        }
    }
}
