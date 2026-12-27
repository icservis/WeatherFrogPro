import Foundation
import WeatherFrogKit

enum AlertPermission: Sendable {
    case notAsked, allowed, refused
}

/// One notification, ready to be shown.
struct AlertMessage: Sendable, Equatable {
    let id: String
    let title: String
    let body: String
    /// Opened by a tap, see `AlertLink`.
    let link: URL?
    let hasSound: Bool
    /// Seconds from now. Zero is at once.
    let delay: TimeInterval
}

/// What the app needs of the system's notifications.
@MainActor
protocol AlertCenter: AnyObject {
    func permission() async -> AlertPermission
    /// Puts the system's question to the person, the first time. Later it only gives the known answer.
    func ask() async -> Bool
    /// Replaces a notification with the same `id`.
    func add(_ message: AlertMessage) async throws
    func removeWaiting(_ ids: [String])
    func removeShown(_ ids: [String])
}

/// Hands a plan over to the system.
@MainActor
struct AlertScheduler {
    let center: any AlertCenter

    /// - Returns: the notices that the system did not take. What waited under their names still waits.
    func apply(
        _ plan: AlertPlan, place: Place.ID, title: String, format: WeatherFormat, timeZone: TimeZone, hasSound: Bool,
        now: Date
    ) async -> Set<String> {
        if !plan.withdraw.isEmpty { center.removeWaiting(plan.withdraw) }
        if !plan.finished.isEmpty { center.removeShown(plan.finished) }
        var refused: Set<String> = []
        // What comes at the same moment croaks once.
        var croaked: Set<Date> = []
        for notice in plan.schedule {
            do {
                try await center.add(AlertMessage(
                    id: notice.id, title: title, body: notice.alert.text(format, timeZone: timeZone),
                    link: notice.alert.tapLink(at: place), hasSound: hasSound && !croaked.contains(notice.fireAt),
                    delay: max(0, notice.fireAt.timeIntervalSince(now))))
                croaked.insert(notice.fireAt)
            } catch {
                refused.insert(notice.id)
            }
        }
        return refused
    }
}
