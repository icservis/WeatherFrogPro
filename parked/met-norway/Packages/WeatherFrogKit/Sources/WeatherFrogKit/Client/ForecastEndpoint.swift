import Foundation

/// One of the proxy's two resources for one place.
enum ForecastEndpoint: Sendable, Hashable {
    case forecast(Coordinate)
    case sun(Coordinate, CalendarDay, UTCOffset)

    var cacheKey: String {
        switch self {
        case let .forecast(place):
            "forecast_\(place.latitudeText)_\(place.longitudeText)"
        case let .sun(place, day, offset):
            "sun_\(place.latitudeText)_\(place.longitudeText)_\(day.text)_\(offset.minutes)"
        }
    }

    /// The query is assembled already encoded, because `URLQueryItem` leaves `+` bare.
    /// Every value here consists of digits, `.`, `-`, `:` and the escaped `%2B`.
    func url(base: URL) -> URL? {
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: true) else { return nil }
        let path: String
        let query: String
        switch self {
        case let .forecast(place):
            path = "/v1/forecast"
            query = "lat=\(place.latitudeText)&lon=\(place.longitudeText)"
        case let .sun(place, day, offset):
            path = "/v1/sun"
            let encodedOffset = offset.text.replacingOccurrences(of: "+", with: "%2B")
            query = "lat=\(place.latitudeText)&lon=\(place.longitudeText)&date=\(day.text)&offset=\(encodedOffset)"
        }
        var prefix = components.percentEncodedPath
        while prefix.hasSuffix("/") { prefix.removeLast() }
        components.percentEncodedPath = prefix + path
        components.percentEncodedQuery = query
        components.fragment = nil
        return components.url
    }
}
