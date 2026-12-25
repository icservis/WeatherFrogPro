import Foundation
import Observation
import WeatherFrogKit

/// The credit that stands beside the weather, shared by all windows.
@MainActor @Observable
final class CreditModel {
    enum Credit: Equatable {
        /// Real weather whose credit has not arrived. A text credit stands in.
        case unavailable
        /// Made-up weather, which carries nobody's name.
        case none
        case service(WeatherCredit)
        #if SAMPLE_WEATHER
        /// Made-up weather on screen: a stand-in takes the mark's room, so that the room can be checked.
        case sample
        #endif

        /// Apple's page about the sources of the weather. The service names it; until then it is known.
        var legalPageURL: URL {
            if case .service(let service) = self { return service.legalPageURL }
            return URL(string: "https://weatherkit.apple.com/legal-attribution.html")!
        }
    }

    private(set) var credit: Credit

    @ObservationIgnored private let provider: ForecastProvider
    @ObservationIgnored private var task: Task<Void, Never>?

    init(provider: ForecastProvider, credit: Credit) {
        self.provider = provider
        self.credit = credit
    }

    /// Called with every load of weather, so a failure is tried again with the next one.
    func load() {
        guard case .unavailable = credit, task == nil else { return }
        task = Task { @concurrent [weak self, provider] in
            let answer: Credit
            do throws(ForecastError) {
                answer = if let service = try await provider.credit() { .service(service) } else { .none }
            } catch {
                answer = .unavailable
            }
            await self?.received(answer)
        }
    }

    private func received(_ answer: Credit) {
        credit = answer
        task = nil
    }
}
