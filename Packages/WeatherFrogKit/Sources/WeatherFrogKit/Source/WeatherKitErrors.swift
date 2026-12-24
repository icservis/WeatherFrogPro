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
            if current as? WeatherError == .permissionDenied { return .notPermitted(detail: detail(of: error)) }
            if details.domain.contains("WDSJWTAuthenticator") {
                // A bad connection and a refusal share domain and code. Only a refusal carries a failure reason:
                // the status the server answered with. Without one, nobody answered.
                return details.localizedFailureReason == nil ? .offline : .notPermitted(detail: detail(of: error))
            }
            next = underlying(current)
        }
        return .unavailable(detail: detail(of: error))
    }

    private static func underlying(_ error: any Error) -> (any Error)? {
        if let declared = (error as NSError).userInfo[NSUnderlyingErrorKey] as? any Error { return declared }
        // WeatherKit's own errors hold their cause as an associated value, such as `networkError(cause)`,
        // and do not declare it. It may sit one level down, behind a label or in a list.
        for child in Mirror(reflecting: error).children {
            if let cause = child.value as? any Error { return cause }
            for inner in Mirror(reflecting: child.value).children {
                if let cause = inner.value as? any Error { return cause }
            }
        }
        return nil
    }

    /// Domain and code only: messages may be long, localised or hold the place asked for.
    private static func detail(of error: any Error) -> String {
        func name(_ error: any Error) -> String {
            let details = error as NSError
            return "\(details.domain) \(details.code)"
        }
        guard let cause = underlying(error) else { return name(error) }
        return String(
            localized: "\(name(error)), underlying \(name(cause))", bundle: #bundle,
            comment: "Technical detail under an error message: an error code, then the code of its cause.")
    }
}
