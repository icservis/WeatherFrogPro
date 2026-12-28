import Foundation
import OSLog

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
    /// The service refused this app. Usually WeatherKit is not switched on for its app ID, or the build is not
    /// signed for it.
    /// `detail` is the original error's domain and code, for a developer to read.
    case notPermitted(detail: String)
    /// The caller went away before an answer arrived.
    case cancelled
    /// Anything else. `detail` as above.
    case unavailable(detail: String)

    /// For the system's log. It never holds the place that was asked for.
    var code: String {
        switch self {
        case .offline: "offline"
        case .notPermitted(let detail): "not permitted, \(detail)"
        case .cancelled: "cancelled"
        case .unavailable(let detail): "unavailable, \(detail)"
        }
    }

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "WeatherFrog", category: "weather")

    /// The page only says that there is no weather. Why is for a developer, and the place is nobody's business.
    public func note() {
        Self.log.error("No new weather: \(code, privacy: .public)")
    }
}
