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
            if text != oldValue { search() }
        }
    }
    private(set) var outcome = Outcome.nothing

    @ObservationIgnored private let towns: TownList?
    @ObservationIgnored private var task: Task<Void, Never>?

    init(towns: TownList?) {
        self.towns = towns
    }

    private func search() {
        task?.cancel()
        // At once, so no result of an older text stands under the new one.
        outcome = .nothing
        let query = text
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard let towns else {
            outcome = .failed
            return
        }
        task = Task {
            let answer: Outcome
            do throws(TownListError) {
                answer = .found(try await towns.towns(matching: query))
            } catch {
                answer = .failed
            }
            guard !Task.isCancelled else { return }
            outcome = answer
        }
    }
}
