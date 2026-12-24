import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct ForecastClientRequestTests {
    @Test(arguments: [
        ("http://proxy.test:8080", "http://proxy.test:8080/v1/forecast?lat=50.09&lon=14.42"),
        ("https://proxy.test/weather/", "https://proxy.test/weather/v1/forecast?lat=50.09&lon=14.42"),
    ])
    func forecastURL(base: String, expected: String) async throws {
        let harness = ClientHarness(baseURL: base)
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok())

        _ = try await harness.client.forecast(at: harness.prague)

        let requests = await harness.transport.requests
        #expect(requests.map { $0.url?.absoluteString } == [expected])
    }

    @Test(arguments: [(60, "%2B01:00"), (0, "%2B00:00"), (345, "%2B05:45"), (-210, "-03:30")])
    func sunURL(minutes: Int, offsetText: String) async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        await harness.transport.enqueue(try ClientHarness.ok("sun-prague.json"))

        _ = try await harness.client.sunTimes(
            at: harness.prague,
            on: #require(CalendarDay(year: 2026, month: 12, day: 24)),
            offset: #require(UTCOffset(minutes: minutes)))

        let requests = await harness.transport.requests
        #expect(requests.map { $0.url?.absoluteString } == [
            "http://proxy.test:8080/v1/sun?lat=50.09&lon=14.42&date=2026-12-24&offset=\(offsetText)"
        ])
    }

    @Test func sunTimesAreKeyedByPlaceDayAndOffset() async throws {
        let harness = ClientHarness()
        defer { harness.remove() }
        let day = try #require(CalendarDay(year: 2026, month: 12, day: 24))
        let nextDay = try #require(CalendarDay(year: 2026, month: 12, day: 25))
        let winter = try #require(UTCOffset(minutes: 60))
        let other = try #require(UTCOffset(minutes: 0))
        let oslo = try #require(Coordinate(latitude: 59.91, longitude: 10.75))
        for _ in 0..<4 {
            await harness.transport.enqueue(try ClientHarness.ok("sun-prague.json"))
        }

        for _ in 0..<2 {
            _ = try await harness.client.sunTimes(at: harness.prague, on: day, offset: winter)
            _ = try await harness.client.sunTimes(at: harness.prague, on: nextDay, offset: winter)
            _ = try await harness.client.sunTimes(at: harness.prague, on: day, offset: other)
            _ = try await harness.client.sunTimes(at: oslo, on: day, offset: winter)
        }

        #expect(await harness.transport.requests.count == 4)
    }
}
