import Foundation

/// How the switch for the weather alerts stands, and what is said under it.
struct AlertSwitch: Equatable {
    let isOn: Bool
    let note: String?
    /// Only the system's settings can help.
    let leadsToSettings: Bool

    /// - Parameter place: which place the alerts are for, in the model's words.
    init(_ state: AlertsModel.State, place: String) {
        // While the system asks, the switch stays where the finger put it.
        isOn = state == .on || state == .asking
        leadsToSettings = state == .refused
        note = switch state {
        case .off, .asking: nil
        case .on: place
        case .refused:
            String(
                localized: "WeatherFrog is not allowed to send notifications.",
                comment: "Under the switch for weather alerts, which stays off.")
        }
    }
}
