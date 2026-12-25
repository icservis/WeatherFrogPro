import Foundation
import WeatherFrogKit

extension OfficialWarning.Severity {
    var name: LocalizedStringResource {
        switch self {
        case .minor: "Severity: minor"
        case .moderate: "Severity: moderate"
        case .severe: "Severity: severe"
        case .extreme: "Severity: extreme"
        case .unknown: "Severity: unknown"
        }
    }
}
