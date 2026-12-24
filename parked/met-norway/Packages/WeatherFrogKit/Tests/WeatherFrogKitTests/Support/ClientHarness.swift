import Foundation
@testable import WeatherFrogKit

/// A client wired to a fake transport, a test clock and a fresh temporary store.
struct ClientHarness {
    let directory: URL
    let transport = FakeTransport()
    let clock = TestClock()
    let store: ForecastStore
    let client: ForecastClient
    let prague = Coordinate(latitude: 50.09, longitude: 14.42)!

    init(baseURL: String = "http://proxy.test:8080") {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "wfk-\(UUID().uuidString)", directoryHint: .isDirectory)
        store = ForecastStore(directory: directory)
        client = ForecastClient(
            baseURL: URL(string: baseURL)!,
            store: store,
            transport: transport,
            now: { [clock] in clock.now })
    }

    func remove() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Lowercase header names, as HTTP/2 sends them.
    static func ok(
        _ fixture: String = "forecast-prague.json",
        expires: String? = "Thu, 24 Dec 2026 15:00:00 GMT",
        extra: [String: String] = [:]
    ) throws -> TransportResponse {
        var headers = ["last-modified": "Thu, 24 Dec 2026 14:24:41 GMT"]
        headers["expires"] = expires
        headers.merge(extra) { _, new in new }
        return TransportResponse(status: 200, headers: headers, body: try Fixtures.data(fixture))
    }
}
