import SwiftUI
import WeatherFrogKit
#if os(macOS)
import AppKit
#endif

/// Tells how closely this window is being looked at, and when the computer wakes up.
struct AttentionObserver: ViewModifier {
    let report: (_ attention: Attention, _ isWake: Bool) -> Void

    #if os(iOS)
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase, initial: true) { _, phase in
                switch phase {
                case .active: report(.front, false)
                case .inactive: report(.visible, false)
                case .background: report(.hidden, false)
                @unknown default: report(.hidden, false)
                }
            }
    }
    #else
    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowReader(found: $window))
            .onChange(of: window) { update() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didHideNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didUnhideNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didMiniaturizeNotification)) { _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didDeminiaturizeNotification)) { _ in update() }
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
                .receive(on: DispatchQueue.main)) { _ in
                    // Drops what expired during sleep and asks again.
                    update(isWake: true)
                }
    }

    /// A window behind another app can still be read, so only a covered or hidden one counts as away.
    private func update(isWake: Bool = false) {
        guard let window else { return }
        #if DEBUG
        if WindowSnapshot.isOn {
            report(.front, isWake)
            WindowSnapshot.take(window)
            return
        }
        #endif
        if !window.occlusionState.contains(.visible) || window.isMiniaturized {
            report(.hidden, isWake)
        } else {
            report(NSApplication.shared.isActive ? .front : .visible, isWake)
        }
    }
    #endif
}

#if os(macOS)
/// Finds the window a view is in.
private struct WindowReader: NSViewRepresentable {
    @Binding var found: NSWindow?

    final class Reader: NSView {
        var moved: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            moved?(window)
        }
    }

    func makeNSView(context: Context) -> Reader {
        let view = Reader()
        let found = $found
        // Not during the view update that puts it there.
        view.moved = { window in Task { found.wrappedValue = window } }
        return view
    }

    func updateNSView(_ view: Reader, context: Context) {}
}
#endif
