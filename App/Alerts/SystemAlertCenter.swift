import SwiftUI
import UserNotifications
import WeatherFrogKit

/// The real notifications. Made at launch and kept, because the system reports a tap to it.
@MainActor
final class SystemAlertCenter: NSObject, AlertCenter, UNUserNotificationCenterDelegate {
    nonisolated private static let linkKey = "link"
    private static let sound = UNNotificationSoundName("croak.caf")

    private let center = UNUserNotificationCenter.current()
    private let links: LinkPost

    init(links: LinkPost) {
        self.links = links
        super.init()
        center.delegate = self
    }

    func permission() async -> AlertPermission {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .refused
        default: .allowed
        }
    }

    func ask() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func add(_ message: AlertMessage) async throws {
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.body
        content.sound = message.hasSound ? UNNotificationSound(named: Self.sound) : nil
        if let link = message.link { content.userInfo = [Self.linkKey: link.absoluteString] }
        // The system does not take a trigger of zero seconds.
        let trigger = message.delay > 0
            ? UNTimeIntervalNotificationTrigger(timeInterval: message.delay, repeats: false) : nil
        try await center.add(UNNotificationRequest(identifier: message.id, content: content, trigger: trigger))
    }

    func removeWaiting(_ ids: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    func removeShown(_ ids: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Also while the app is in front, where the system would keep it back.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let link = response.notification.request.content.userInfo[Self.linkKey] as? String
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let url = link.flatMap(URL.init(string:)), let target = AlertLink(url) {
            Task { @MainActor in await self.open(target) }
        }
        completionHandler()
    }

    private func open(_ target: AlertLink) async {
        switch target {
        case .agency(let page):
            #if os(macOS)
            NSWorkspace.shared.open(page)
            #else
            await UIApplication.shared.open(page)
            #endif
        case .place(let link):
            #if os(macOS)
            // As an address to this very app, for which the system opens a window if there is none.
            guard let url = link.url else { return }
            _ = try? await NSWorkspace.shared.open(
                [url], withApplicationAt: Bundle.main.bundleURL, configuration: NSWorkspace.OpenConfiguration())
            #else
            links.receive(link)
            #endif
        }
    }
}
