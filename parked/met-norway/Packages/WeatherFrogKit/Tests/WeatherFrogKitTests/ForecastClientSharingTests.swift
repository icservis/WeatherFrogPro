import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct ForecastClientSharingTests {
    /// Starts callers while the transport is held, and waits until all have joined the request.
    private func start(
        _ count: Int, on harness: ClientHarness
    ) async -> [Task<Fetched<Forecast>, any Error>] {
        await harness.transport.hold()
        var tasks: [Task<Fetched<Forecast>, any Error>] = []
        for index in 1...count {
            tasks.append(Task { try await harness.client.forecast(at: harness.prague) })
            while await harness.client.callers(waitingFor: .forecast(harness.prague)) < index {
                await Task.yield()
            }
        }
        return tasks
    }

    @Test(.timeLimit(.minutes(1)))
    func simultaneousRequestsShareOneCall() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())

        let tasks = await start(5, on: harness)
        await harness.transport.release()

        for task in tasks {
            #expect(try await task.value.value.steps.count == 92)
        }
        #expect(await harness.transport.requests.count == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingTheFirstCallerDoesNotBreakTheOthers() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())

        let tasks = await start(3, on: harness)
        tasks[0].cancel()
        await harness.transport.release()

        for task in tasks.dropFirst() {
            let answer = try await task.value
            #expect(answer.value.steps.count == 92)
            #expect(!answer.isStale)
        }
        _ = await tasks[0].result
        #expect(await harness.transport.requests.count == 1)
    }

    @Test func aFinishedRequestIsNotReused() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueueFailure()
        await harness.transport.enqueue(try ClientHarness.ok())

        await #expect(throws: ForecastError.offline) {
            try await harness.client.forecast(at: harness.prague)
        }
        let answer = try await harness.client.forecast(at: harness.prague)

        #expect(answer.value.steps.count == 92)
        #expect(await harness.client.callers(waitingFor: .forecast(harness.prague)) == 0)
    }
}
