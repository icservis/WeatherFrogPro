import Foundation
import WeatherFrogKit
import WidgetKit

extension WidgetTeller {
    /// `nil` in a build whose widgets, if it has any, share nothing with the app. Reloading them would change nothing.
    /// Call before any view reads the units: it brings along those chosen before there was a shared folder.
    static func standard() -> WidgetTeller? {
        guard let shared = SharedGroup.defaults else { return nil }
        let own = Bundle.main.bundleIdentifier.flatMap(UserDefaults.standard.persistentDomain)
        UnitChoices.takeOver(own ?? [:], in: shared)
        let teller = WidgetTeller(units: { UnitChoices(storedIn: shared) }) {
            WidgetCenter.shared.reloadAllTimelines()
        }
        // The units can be changed in several windows, also in one without weather.
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: shared, queue: .main
        ) { _ in
            MainActor.assumeIsolated { teller.hearUnits() }
        }
        return teller
    }
}
