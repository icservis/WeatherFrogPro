import Foundation
import WeatherFrogKit

/// What is said about the weather of a whole drive: the sentence, and what is missing.
struct RoadReport: Sendable, Hashable {
    enum Missing: Sendable, Hashable {
        /// Some stops have no answer, of so many.
        case part(Int, of: Int)
        /// None has one.
        case all(ForecastError)
        /// One gets to every stop after the last hour of its forecast.
        case tooFar

        var sentence: LocalizedStringResource {
            switch self {
            case .part(let count, let all):
                LocalizedStringResource(
                    "No weather for \(count) of \(all) places.",
                    comment: "On a drive: of so many stops on the way some have no weather.")
            case .all(let error): error.sentence
            case .tooFar: "The forecast does not reach that far."
            }
        }
    }

    let summary: RoadSummary?
    /// `nil` as long as an answer may still come.
    let missing: Missing?

    init(_ drive: RoadDrive) {
        summary = drive.summary
        let failures = drive.stops.compactMap { stop in
            if case .failed(let error) = stop.weather { error } else { nil }
        }
        let isKnown = drive.stops.contains { $0.reading != nil }
        if drive.stops.contains(where: { $0.weather == .onItsWay }) {
            missing = nil
        } else if let first = failures.first {
            missing = failures.count == drive.stops.count ? .all(first) : .part(failures.count, of: drive.stops.count)
        } else {
            missing = isKnown ? nil : .tooFar
        }
    }

    /// All of it, for VoiceOver when it comes.
    func spoken(_ format: WeatherFormat) -> String {
        [summary?.text(format), missing.map { String(localized: $0.sentence) }].compactMap(\.self)
            .joined(separator: " ")
    }
}
