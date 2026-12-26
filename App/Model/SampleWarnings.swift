#if SAMPLE_WEATHER
import Foundation
import WeatherFrogKit

/// Puts so many made-up warnings on every forecast, for looking at one, two or three of them.
struct SampleWarnings: WeatherSource {
    let source: SampleWeatherSource
    /// With 0 every forecast stays as it is.
    let count: Int

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        let made = try await source.forecast(at: place)
        guard count > 0 else { return made }
        return Forecast(
            place: made.place, fetchedAt: made.fetchedAt, current: made.current, hours: made.hours, days: made.days,
            warnings: made.warnings.map {
                Expiring(
                    WarningReport(coverage: .available, warnings: Array(Self.all.prefix(count))), expires: $0.expires)
            })
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { try await source.credit() }

    private static let all: [OfficialWarning] = [
        ("Sample: strong wind", OfficialWarning.Severity.severe, "Sample Weather Service"),
        ("Sample: persistent rain", .moderate, "Sample Weather Service"),
        ("Sample: high water on small rivers", .minor, "Sample River Authority"),
    ].enumerated().compactMap { index, warning in
        URL(string: "https://example.com/sample-\(index + 1)").map {
            OfficialWarning(
                agency: warning.2, summary: warning.0, region: "Sample region", severity: warning.1, detailsURL: $0)
        }
    }
}
#endif
