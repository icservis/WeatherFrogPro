import Foundation
import WeatherKit

extension ForecastError {
    private static let offlineCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
        .timedOut, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
    ]

    /// Sorts any error into the few cases the app can act on.
    static func classify(_ error: any Error) -> ForecastError {
        // The real reason is often wrapped, so follow the chain. The limit guards against a loop.
        var next: (any Error)? = error
        for _ in 0..<8 {
            guard let current = next else { break }
            let details = current as NSError
            if current is CancellationError { return .cancelled }
            if details.domain == NSURLErrorDomain {
                let code = URLError.Code(rawValue: details.code)
                if code == .cancelled { return .cancelled }
                if offlineCodes.contains(code) { return .offline }
            }
            if current as? WeatherError == .permissionDenied || details.domain.contains("WDSJWTAuthenticator") {
                return .notPermitted(detail: detail(of: error))
            }
            next = underlying(current)
        }
        return .unavailable(detail: detail(of: error))
    }

    private static func underlying(_ error: any Error) -> (any Error)? {
        (error as NSError).userInfo[NSUnderlyingErrorKey] as? any Error
    }

    /// Domain and code only: messages may be long, localised or hold the place asked for.
    private static func detail(of error: any Error) -> String {
        func name(_ error: any Error) -> String {
            let details = error as NSError
            return "\(details.domain) \(details.code)"
        }
        guard let cause = underlying(error) else { return name(error) }
        return "\(name(error)), underlying \(name(cause))"
    }
}
