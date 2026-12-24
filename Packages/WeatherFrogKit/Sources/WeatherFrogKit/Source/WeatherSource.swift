import Foundation

/// Where forecasts come from. The only place that may know the service behind them.
public protocol WeatherSource: Sendable {
    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast
    /// `nil` for made-up weather, which must not carry anyone's name.
    func credit() async throws(ForecastError) -> WeatherCredit?
}

/// The credit that must be visible wherever the weather is shown.
public struct WeatherCredit: Sendable, Hashable, Codable {
    public let serviceName: String
    /// The service's mark for a light and a dark background.
    public let markOnLightURL: URL
    public let markOnDarkURL: URL
    /// The page that lists the other data sources.
    public let legalPageURL: URL

    public init(serviceName: String, markOnLightURL: URL, markOnDarkURL: URL, legalPageURL: URL) {
        self.serviceName = serviceName
        self.markOnLightURL = markOnLightURL
        self.markOnDarkURL = markOnDarkURL
        self.legalPageURL = legalPageURL
    }
}

public enum ForecastError: Error, Sendable, Hashable {
    /// The service could not be reached.
    case offline
    /// The service could not sign this app in. Usually WeatherKit is not switched on for its app ID, or the build
    /// is not signed for it. A failing connection may look the same, so never present this as a certain refusal.
    /// `detail` is the original error's domain and code, for a developer to read.
    case notPermitted(detail: String)
    /// The caller went away before an answer arrived.
    case cancelled
    /// Anything else. `detail` as above.
    case unavailable(detail: String)
}
