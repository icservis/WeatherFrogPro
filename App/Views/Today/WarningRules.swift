import CoreGraphics
import WeatherFrogKit

extension [OfficialWarning] {
    /// The most severe first, those of one severity as they were delivered. An exact copy is left out.
    var bySeverity: [OfficialWarning] {
        enumerated()
            .filter { firstIndex(of: $0.element) == $0.offset }
            .sorted { ($0.element.severity.rank, $0.offset) < ($1.element.severity.rank, $1.offset) }
            .map(\.element)
    }
}

extension OfficialWarning.Severity {
    fileprivate var rank: Int {
        switch self {
        case .extreme: 0
        case .severe: 1
        case .moderate: 2
        case .minor: 3
        case .unknown: 4
        }
    }
}

/// Where the upper edge of the sheet with all warnings in full stands.
enum WarningsRim {
    /// - Parameter page: the edge of the page below. The sheet never covers less than what was tapped, and
    ///   the frog comes along.
    static func rim(count: Int, page: CGFloat?) -> CGFloat {
        let own: CGFloat = switch count {
        case ...2: 344
        case 3: 196
        default: SheetMotion.usualRim
        }
        return min(own, page ?? own)
    }
}
