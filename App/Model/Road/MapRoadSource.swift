import MapKit
import WeatherFrogKit

/// Roads for a car from Apple's maps. What comes back is in memory only, and nothing of it reaches the log.
struct MapRoadSource: RoadSource {
    @MainActor
    func road(from: Coordinate, to: Coordinate, leaving: Date) async throws(RoadError) -> Road {
        let request = MKDirections.Request()
        request.source = Self.item(from)
        request.destination = Self.item(to)
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        request.departureDate = leaving
        return try await MapQuestion(request).answer().get()
    }

    private static func item(_ place: Coordinate) -> MKMapItem {
        if #available(iOS 26, macOS 26, *) {
            return MKMapItem(location: CLLocation(latitude: place.latitude, longitude: place.longitude), address: nil)
        }
        return MKMapItem(placemark: MKPlacemark(
            coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)))
    }
}

/// One question to the map service. Make a new one for each.
@MainActor
private final class MapQuestion {
    private let directions: MKDirections
    private var waiter: CheckedContinuation<Result<Road, RoadError>, Never>?

    init(_ request: MKDirections.Request) {
        directions = MKDirections(request: request)
    }

    func answer() async -> Result<Road, RoadError> {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: .failure(.cancelled))
                    return
                }
                waiter = continuation
                // Read where it arrives, as only the road itself may go from one thread to another.
                directions.calculate { @Sendable response, error in
                    let result = Self.road(response, error)
                    Task { @MainActor in self.deliver(result) }
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.directions.cancel()
                // Nothing says that a cancelled question is still answered.
                self.deliver(.failure(.cancelled))
            }
        }
    }

    private func deliver(_ result: Result<Road, RoadError>) {
        waiter?.resume(returning: result)
        waiter = nil
    }

    nonisolated private static func road(
        _ response: MKDirections.Response?, _ error: (any Error)?
    ) -> Result<Road, RoadError> {
        if let error { return .failure(RoadError(error)) }
        guard let route = response?.routes.first else { return .failure(.noRoad) }
        let line = route.polyline
        let track = UnsafeBufferPointer(start: line.points(), count: line.pointCount)
            .map { (latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        let road = Road(track: track, length: route.distance, duration: route.expectedTravelTime)
        return road.map(Result.success) ?? .failure(.unavailable(detail: "a road without length or time"))
    }
}

extension RoadError {
    /// Sorts an error of the map service into the cases that the page tells apart.
    init(_ error: any Error) {
        switch ForecastError.classify(error) {
        // Asked first: without a network the map service may say that there is no road.
        case .offline: self = .offline
        case .cancelled: self = .cancelled
        case .notPermitted(let detail), .unavailable(let detail):
            self = switch (error as? MKError)?.code {
            // An end that is on no map cannot be reached by a road either.
            case .directionsNotFound, .placemarkNotFound: .noRoad
            case .loadingThrottled: .tooMany
            case .serverFailure where Self.isAnswer(error as NSError): .noRoad
            default: .unavailable(detail: detail)
            }
        }
    }

    /// For a road over the sea the service speaks of a failure of the server, and only a number beside it tells that it
    /// had an answer. Apple documents neither. These were seen between places without a road, and with any other number
    /// the page says less, and nothing wrong.
    private static func isAnswer(_ error: NSError) -> Bool {
        [7, 8, 16].contains(error.userInfo["MKDirectionsErrorCode"] as? Int)
    }
}
