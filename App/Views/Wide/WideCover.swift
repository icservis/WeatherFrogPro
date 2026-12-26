import SwiftUI

/// What stands in the place of the page in a wide window, while its sky and the places stay.
enum WideCover: Sendable, Hashable {
    case chart, map
}

extension WindowState {
    /// - Parameter hasWeather: without any there is no chart, and the page says why.
    func wideCover(hasWeather: Bool) -> WideCover? {
        if isShowingMap { .map } else if page == .chart, hasWeather { .chart } else { nil }
    }

    func close(_ cover: WideCover) {
        switch cover {
        case .chart: if page == .chart { page = .today }
        case .map: isShowingMap = false
        }
    }
}

extension Animation {
    /// The chart or the map comes in the place of the page.
    static let coverFades = Animation.easeInOut(duration: 0.3)
}
