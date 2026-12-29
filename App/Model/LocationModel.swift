import Foundation
import Observation
import WeatherFrogKit

/// Finds where the person is, the same for every window. What it finds is kept in the place book.
@MainActor @Observable
final class LocationModel {
    private(set) var isLocating = false
    /// Why the last try brought nothing.
    private(set) var problem: LocationFailure?
    /// How often the way was barred and the person has opened it in the system's settings.
    private(set) var openings = 0

    @ObservationIgnored private let places: PlacesModel
    @ObservationIgnored private let towns: TownList?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var taskMayAsk = false
    /// Counts tries, so that a late answer to a cancelled one is dropped.
    @ObservationIgnored private var generation = 0

    init(places: PlacesModel, towns: TownList?) {
        self.places = places
        self.towns = towns
    }

    /// A person tapped, so the system may put its question.
    func ask() {
        start(mayAsk: true)
    }

    /// On the app's own account, which never brings up the system's question.
    func refreshIfDue() {
        if places.book.isHereOld(at: .now) { start(mayAsk: false) }
    }

    /// Where the person is, for something that they asked for. One found a few minutes ago is good enough.
    func find() async -> Result<Place, LocationFailure> {
        if let here = places.book.here, !places.book.isHereOld(at: .now) { return .success(here.place) }
        ask()
        // Another one may take over in the meantime.
        while let task { await task.value }
        if let problem { return .failure(problem) }
        guard let here = places.book.here, !places.book.isHereOld(at: .now) else { return .failure(.cancelled) }
        return .success(here.place)
    }

    func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        isLocating = false
    }

    /// The person may have changed the settings while away.
    func reviewPermission() {
        switch problem {
        case .denied, .restricted, .switchedOff:
            #if DEBUG
            if UserDefaults.standard.string(forKey: "sampleLocation") != nil { return }
            #endif
            if DeviceLocation.isAllowedOrUnasked {
                problem = nil
                // The tap that found the way barred is answered now.
                start(mayAsk: false)
                openings += 1
            }
        default:
            // Barred meanwhile. The place found before goes too, also when no window shows it.
            if places.book.here != nil, isBarred { start(mayAsk: false) }
        }
    }

    private var isBarred: Bool {
        #if DEBUG
        if let sample = UserDefaults.standard.string(forKey: "sampleLocation") {
            return ["denied", "off", "restricted"].contains(sample)
        }
        #endif
        return !DeviceLocation.isAllowedOrUnasked
    }

    private func start(mayAsk: Bool) {
        // One at a time. A tap takes over from a try that could not have asked.
        if task != nil {
            guard mayAsk, !taskMayAsk else { return }
            cancel()
        }
        generation += 1
        let generation = generation
        taskMayAsk = mayAsk
        isLocating = true
        if mayAsk { problem = nil }
        task = Task {
            let result: Result<Place, LocationFailure>
            do throws(LocationFailure) {
                result = .success(try await find(mayAsk: mayAsk))
            } catch {
                result = .failure(error)
            }
            guard generation == self.generation else { return }
            task = nil
            isLocating = false
            finish(result)
        }
    }

    private func find(mayAsk: Bool) async throws(LocationFailure) -> Place {
        let found = try await position(mayAsk: mayAsk)
        // Rounded at once: nothing finer is used or kept.
        guard let coordinate = Coordinate(latitude: found.latitude, longitude: found.longitude) else {
            throw .notFound
        }
        let near = try? await towns?.nearestTown(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return Place(kind: .here(near: near), coordinate: coordinate)
    }

    private func position(mayAsk: Bool) async throws(LocationFailure) -> (latitude: Double, longitude: Double) {
        #if DEBUG
        // `-sampleLocation prague|none|denied|off|restricted|looking` stands in for the system, which is then
        // not asked. `looking` never ends.
        switch UserDefaults.standard.string(forKey: "sampleLocation") {
        case "prague": return (50.088, 14.4208)
        case "none": throw .notFound
        case "denied": throw .denied
        case "off": throw .switchedOff
        case "restricted": throw .restricted
        case "looking":
            try? await Task.sleep(for: .seconds(3600))
            throw .cancelled
        default: break
        }
        #endif
        return try await DeviceLocation().coordinate(mayAsk: mayAsk)
    }

    private func finish(_ result: Result<Place, LocationFailure>) {
        switch result {
        case .success(let place):
            problem = nil
            places.locate(place)
        case .failure(.notAsked), .failure(.cancelled):
            break
        case .failure(let failure):
            problem = failure
            // An old position must not pass for the present one once the app may no longer look.
            if failure != .notFound { places.forgetHere() }
        }
    }
}
