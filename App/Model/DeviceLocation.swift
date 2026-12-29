import CoreLocation

enum LocationFailure: Error {
    /// The system has not asked the person yet, and this time it may not.
    case notAsked
    case denied
    case restricted
    /// Location Services are off for the whole device.
    case switchedOff
    case notFound
    case cancelled
}

/// Where the device is, asked for once. Make a new one for each question.
@MainActor
final class DeviceLocation: NSObject, CLLocationManagerDelegate {
    private enum Event {
        case permission
        case location(latitude: Double, longitude: Double)
        case failed(isDenied: Bool)
        case cancelled
    }

    private let manager = CLLocationManager()
    private var waiter: CheckedContinuation<Event, Never>?
    private var isAwaitingPermission = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    }

    /// Whether nothing stands in the way of asking.
    static var isAllowedOrUnasked: Bool {
        switch CLLocationManager().authorizationStatus {
        case .denied, .restricted: false
        default: true
        }
    }

    /// Whether the person has said yes, so that the system has nothing to ask.
    static var isAllowed: Bool { isAllowedOrUnasked && CLLocationManager().authorizationStatus != .notDetermined }

    /// - Parameter mayAsk: whether the system may put its question to the person.
    func coordinate(mayAsk: Bool) async throws(LocationFailure) -> (latitude: Double, longitude: Double) {
        if manager.authorizationStatus == .notDetermined {
            guard mayAsk else { throw .notAsked }
            isAwaitingPermission = true
            let event = await next { manager.requestWhenInUseAuthorization() }
            isAwaitingPermission = false
            if case .cancelled = event { throw .cancelled }
        }
        switch manager.authorizationStatus {
        case .denied: throw await Self.areServicesOn() ? .denied : .switchedOff
        case .restricted: throw .restricted
        case .notDetermined: throw .notAsked
        default: break
        }
        switch await next({ manager.requestLocation() }) {
        case .location(let latitude, let longitude): return (latitude, longitude)
        case .failed(let isDenied): throw isDenied ? .denied : .notFound
        case .cancelled: throw .cancelled
        case .permission: throw .notFound
        }
    }

    /// Not on the main thread, which the system warns about.
    @concurrent private static func areServicesOn() async -> Bool {
        CLLocationManager.locationServicesEnabled()
    }

    private func next(_ start: () -> Void) async -> Event {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(returning: .cancelled)
                } else {
                    waiter = continuation
                    start()
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.manager.stopUpdatingLocation()
                self.deliver(.cancelled)
            }
        }
    }

    private func deliver(_ event: Event) {
        waiter?.resume(returning: event)
        waiter = nil
    }

    // The manager is made on the main thread, so it calls back there.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let isDecided = manager.authorizationStatus != .notDetermined
        MainActor.assumeIsolated {
            // Also called right after the delegate is set, before any answer.
            if isDecided, isAwaitingPermission { deliver(.permission) }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        let latitude = coordinate.latitude, longitude = coordinate.longitude
        MainActor.assumeIsolated { deliver(.location(latitude: latitude, longitude: longitude)) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let isDenied = (error as? CLError)?.code == .denied
        MainActor.assumeIsolated { deliver(.failed(isDenied: isDenied)) }
    }
}
