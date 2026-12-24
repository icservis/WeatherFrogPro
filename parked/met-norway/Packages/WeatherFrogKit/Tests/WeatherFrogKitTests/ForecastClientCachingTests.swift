import Foundation
import Testing
@testable import WeatherFrogKit

/// The harness clock starts at 14:33:07 and `ok()` expires at 15:00:00.
@Suite struct ForecastClientCachingTests {
    private func date(_ text: String) throws -> Date {
        try Date(text, strategy: .iso8601)
    }

    @Test func unexpiredAnswerNeedsNoRequest() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())

        _ = try await harness.client.forecast(at: harness.prague)
        harness.clock.advance(by: 26 * 60)
        let second = try await harness.client.forecast(at: harness.prague)

        #expect(await harness.transport.requests.count == 1)
        #expect(!second.isStale)
        #expect(second.value.steps.count == 92)
        #expect(second.expires == (try date("2026-12-24T15:00:00Z")))
    }

    @Test func expiredAnswerIsRevalidatedAnd304KeepsTheBody() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())
        await harness.transport.enqueue(TransportResponse(
            status: 304, headers: ["expires": "Thu, 24 Dec 2026 16:00:00 GMT"]))

        _ = try await harness.client.forecast(at: harness.prague)
        harness.clock.advance(by: 30 * 60)
        let second = try await harness.client.forecast(at: harness.prague)
        let third = try await harness.client.forecast(at: harness.prague)

        let requests = await harness.transport.requests
        try #require(requests.count == 2)
        #expect(requests[0].value(forHTTPHeaderField: "If-Modified-Since") == nil)
        #expect(requests[1].value(forHTTPHeaderField: "If-Modified-Since") == "Thu, 24 Dec 2026 14:24:41 GMT")
        #expect(second.value.steps.count == 92)
        #expect(!second.isStale)
        #expect(second.expires == (try date("2026-12-24T16:00:00Z")))
        #expect(third.expires == second.expires)
    }

    @Test func a304SetsAndClearsTheStaleMark() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())
        await harness.transport.enqueue(TransportResponse(status: 304, headers: ["x-forecast-stale": "1"]))
        await harness.transport.enqueue(TransportResponse(status: 304))

        _ = try await harness.client.forecast(at: harness.prague)
        harness.clock.advance(by: 3600)
        let marked = try await harness.client.forecast(at: harness.prague)
        let stillMarked = try await harness.client.forecast(at: harness.prague)
        harness.clock.advance(by: 3600)
        let cleared = try await harness.client.forecast(at: harness.prague)

        #expect(marked.isStale)
        #expect(stillMarked.isStale)
        #expect(!cleared.isStale)
        #expect(await harness.transport.requests.count == 3)
    }

    @Test(arguments: [nil, "tomorrow", ""] as [String?])
    func unusableExpiresMeansThirtyMinutes(expires: String?) async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok(expires: expires))

        let answer = try await harness.client.forecast(at: harness.prague)

        #expect(answer.expires == harness.clock.now.addingTimeInterval(1800))
    }

    @Test(arguments: [
        TransportResponse(status: 500),
        TransportResponse(status: 502),
        TransportResponse(status: 503, headers: ["retry-after": "60"]),
        TransportResponse(status: 429),
        TransportResponse(status: 400),
        TransportResponse(status: 200, body: Data("<html>".utf8)),
        nil,
    ] as [TransportResponse?])
    func failureReturnsTheOlderAnswerMarkedStale(failure: TransportResponse?) async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())
        if let failure {
            await harness.transport.enqueue(failure)
        } else {
            await harness.transport.enqueueFailure()
        }
        await harness.transport.enqueue(TransportResponse(status: 304))

        let first = try await harness.client.forecast(at: harness.prague)
        harness.clock.advance(by: 3600)
        let second = try await harness.client.forecast(at: harness.prague)
        let third = try await harness.client.forecast(at: harness.prague)

        #expect(second.isStale)
        #expect(second.value == first.value)
        #expect(second.fetchedAt == first.fetchedAt)
        // The stored answer survived the failure and can still be revalidated.
        #expect(!third.isStale)
        #expect(third.value == first.value)
        let requests = await harness.transport.requests
        #expect(requests.last?.value(forHTTPHeaderField: "If-Modified-Since") != nil)
    }

    @Test func proxyStaleHeaderMarksTheAnswerAlsoFromTheStore() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok(extra: ["x-forecast-stale": "1"]))

        let first = try await harness.client.forecast(at: harness.prague)
        let cached = try await harness.client.forecast(at: harness.prague)

        #expect(first.isStale)
        #expect(cached.isStale)
        #expect(await harness.transport.requests.count == 1)
    }

    @Test(arguments: [
        (TransportResponse(status: 429, headers: ["retry-after": "120"]),
         ForecastError.throttled(retryAt: Date(timeIntervalSince1970: 1_798_122_907))),
        (TransportResponse(status: 503, headers: ["retry-after": "Thu, 24 Dec 2026 15:00:00 GMT"]),
         .throttled(retryAt: Date(timeIntervalSince1970: 1_798_124_400))),
        (TransportResponse(status: 400, body: Data(#"{"error":"bad lat"}"#.utf8)),
         .rejected(status: 400, message: "bad lat")),
        (TransportResponse(status: 404), .rejected(status: 404, message: nil)),
        (TransportResponse(status: 502), .serverFailure(status: 502)),
        (TransportResponse(status: 503), .serverFailure(status: 503)),
        (TransportResponse(status: 200, body: Data("{}".utf8)), .unreadableAnswer),
        (TransportResponse(status: 304), .unreadableAnswer),
    ])
    func typedErrorWithNothingStored(response: TransportResponse, expected: ForecastError) async {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(response)

        await #expect(throws: expected) {
            try await harness.client.forecast(at: harness.prague)
        }
    }

    @Test func noConnectionIsOffline() async {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueueFailure()

        await #expect(throws: ForecastError.offline) {
            try await harness.client.forecast(at: harness.prague)
        }
    }

    @Test func storedBodyThatNoLongerDecodesIsAMiss() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.store.save(
            StoredResponse(
                body: Data("{}".utf8), savedAt: harness.clock.now,
                expires: harness.clock.now.addingTimeInterval(3600),
                lastModified: "Thu, 24 Dec 2026 14:00:00 GMT", isStale: false),
            for: ForecastEndpoint.forecast(harness.prague).cacheKey)
        await harness.transport.enqueue(try ClientHarness.ok())

        let answer = try await harness.client.forecast(at: harness.prague)

        #expect(answer.value.steps.count == 92)
        let requests = await harness.transport.requests
        #expect(requests.first?.value(forHTTPHeaderField: "If-Modified-Since") == nil)
    }
}
