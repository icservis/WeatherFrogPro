import CoreLocation
import Foundation
import Observation
import WeatherFrogKit

/// Searches the town list while a person types.
@MainActor @Observable
final class TownSearch {
    enum Outcome: Equatable {
        /// No text, or the answer is not there yet.
        case nothing
        case found([Town])
        case failed
    }

    var text = "" {
        didSet {
            guard text != oldValue else { return }
            // At once, so no result of an older text stands under the new one.
            outcome = .nothing
            search()
        }
    }
    private(set) var outcome = Outcome.nothing

    /// Where the drive begins. Towns near it come first. It goes nowhere but to the list on this device.
    @ObservationIgnored var near: Coordinate? {
        didSet {
            // The result that stands stays until the new one is there.
            if hasMoved { search() }
        }
    }
    /// The start of the last search. Counted from there, many small steps are a long way too.
    @ObservationIgnored private var searchedNear: Coordinate?
    @ObservationIgnored private let towns: TownList?
    @ObservationIgnored private var task: Task<Void, Never>?

    init(towns: TownList?) {
        self.towns = towns
    }

    /// Whether the start is so far from that of the last search, in metres, that the order can change much.
    private var hasMoved: Bool {
        guard let near, let searchedNear else { return near != searchedNear }
        return CLLocation(latitude: near.latitude, longitude: near.longitude)
            .distance(from: CLLocation(latitude: searchedNear.latitude, longitude: searchedNear.longitude)) > 10_000
    }

    private func search() {
        task?.cancel()
        let query = text, start = near
        searchedNear = start
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard let towns else {
            outcome = .failed
            return
        }
        task = Task {
            let answer: Outcome
            do throws(TownListError) {
                answer = .found(try await towns.towns(matching: query, near: start))
            } catch {
                answer = .failed
            }
            guard !Task.isCancelled else { return }
            outcome = answer
        }
    }
}
