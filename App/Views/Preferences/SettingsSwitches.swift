import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The weather alerts and the sounds.
struct SettingsSwitches: View {
    let alerts: AlertsModel
    let sounds: FrogSounds
    let palette: Palette
    /// Rows of 44 and not 52, for the Mac's window.
    var isPanel = false

    @AppStorage(FrogSounds.key) private var hasSound = FrogSounds.isOnAtFirst

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AlertRows(alerts: alerts, palette: palette, isPanel: isPanel)
            SwitchRow(
                title: Text("Sound", comment: "Setting: whether the frog and the weather alerts may be heard."),
                isOn: Binding { hasSound } set: { isOn in
                    hasSound = isOn
                    alerts.hasSound = isOn
                    // So that it is known what was turned on.
                    if isOn { sounds.play(.croak) }
                },
                height: isPanel ? 44 : 52)
        }
        .tint(Color(palette.blue))
    }
}

private struct AlertRows: View {
    let alerts: AlertsModel
    let palette: Palette
    let isPanel: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let look = AlertSwitch(state, place: alerts.note)
        VStack(alignment: .leading, spacing: 0) {
            SwitchRow(
                title: Text(
                    "Weather alerts", comment: "Setting: notifications when rain, storm or other bad weather comes."),
                isOn: Binding { look.isOn } set: { isOn in
                    if isOn { Task { await alerts.turnOn() } } else { alerts.turnOff() }
                },
                height: isPanel ? 44 : 52)
            if let note = look.note {
                Text(verbatim: note)
                    .sheetText(.small)
                    .foregroundStyle(Color(palette.ink2))
                    .padding(.trailing, typeSize.isAccessibilitySize ? 0 : isPanel ? 64 : 84)
                    .padding(.top, isPanel ? -5 : -4)
                    .padding(.bottom, look.leadsToSettings ? isPanel ? 0 : 2 : isPanel ? 6 : 10)
            }
            if look.leadsToSettings {
                NotificationSettingsButton(palette: palette)
                    .padding(.bottom, isPanel ? -1 : 4)
            }
        }
        .onChange(of: alerts.state) { old, new in
            // The answer changes something under the switch, away from where VoiceOver stands.
            if old == .asking, let note = AlertSwitch(new, place: alerts.note).note {
                AccessibilityNotification.Announcement(note).post()
            }
        }
    }

    private var state: AlertsModel.State {
        #if DEBUG
        // `-showAlerts on|refused`, for pictures of what takes an answer to the system's question.
        switch UserDefaults.standard.string(forKey: "showAlerts") {
        case "on": return .on
        case "refused": return .refused
        default: break
        }
        #endif
        return alerts.state
    }
}

private struct SwitchRow: View {
    let title: Text
    @Binding var isOn: Bool
    let height: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            // Beside the largest words there is no room for it.
            VStack(alignment: .leading, spacing: 8) {
                title
                    .sheetText(.body, .medium)
                    .accessibilityHidden(true)
                control.labelsHidden()
            }
            .padding(.vertical, 8)
        } else {
            control.frame(minHeight: height)
        }
    }

    private var control: some View {
        Toggle(isOn: $isOn) {
            title
                .sheetText(.body, .medium)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        #if os(macOS)
        .controlSize(.large)
        #endif
    }
}

/// Opens the system's settings where the notifications of this app are.
private struct NotificationSettingsButton: View {
    let palette: Palette

    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            #if os(iOS)
            let address = UIApplication.openNotificationSettingsURLString
            #else
            let address = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id="
                + (Bundle.main.bundleIdentifier ?? "")
            #endif
            if let url = URL(string: address) { openURL(url) }
        } label: {
            Text("Open Settings")
        }
        .buttonStyle(QuietLinkStyle(palette: palette))
    }
}

/// Words in blue that lead away.
struct QuietLinkStyle: ButtonStyle {
    let palette: Palette
    /// The arrow of a way out of the app.
    var hasArrow = false

    @ScaledMetric(relativeTo: .subheadline) private var arrow = 12

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 9) {
            configuration.label
                .sheetText(.body, .semibold)
                .multilineTextAlignment(.leading)
            if hasArrow {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: arrow, weight: .medium))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color(palette.blue))
        .frame(minHeight: 44)
        .contentShape(.rect)
        .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
