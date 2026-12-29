import SwiftUI

/// Gives a page the appearance the device is set to, whatever its window has.
///
/// The clock has the colour of the window's appearance, and SwiftUI has no way to change only the clock:
/// over a dark sky the page makes the whole window dark, see `clockScheme`. This modifier around it undoes
/// that for everything in it.
struct OwnAppearance: ViewModifier {
    /// Lies over such a page, so its own window must follow the device again.
    var isPresented = false

    #if os(iOS)
    @State private var device = DeviceAppearance.current

    func body(content: Content) -> some View {
        if isPresented {
            own(content).preferredColorScheme(device)
        } else {
            own(content)
        }
    }

    private func own(_ content: Content) -> some View {
        content
            .environment(\.colorScheme, device)
            .background { DeviceAppearance(scheme: $device) }
            .backgroundPreferenceValue(ClockScheme.self) { WindowAppearance(scheme: $0) }
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

/// The appearance of the device for what lies over the whole window. It leaves the window alone: with two that set it,
/// the one that goes would undo what the one below has set. That one lets go of the window meanwhile, see
/// `leavesClock`.
struct DeviceColors: ViewModifier {
    #if os(iOS)
    @State private var device = DeviceAppearance.current

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, device)
            .background { DeviceAppearance(scheme: $device) }
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

extension View {
    /// The appearance whose clock can be read over this view, inside `OwnAppearance`.
    func clockScheme(_ scheme: ColorScheme) -> some View {
        preference(key: ClockScheme.self, value: scheme)
    }

    /// Another page lies over this one, and the clock is written on that.
    func leavesClock(isCovered: Bool) -> some View {
        transformPreference(ClockScheme.self) { if isCovered { $0 = nil } }
    }
}

private struct ClockScheme: PreferenceKey {
    static let defaultValue: ColorScheme? = nil

    static func reduce(value: inout ColorScheme?, nextValue: () -> ColorScheme?) {
        value = value ?? nextValue()
    }
}

#if os(iOS)
/// Sets the appearance of the window for as long as it is in it. `preferredColorScheme` would set that of
/// the whole scene, and nothing would tell the device's own any more.
private struct WindowAppearance: UIViewRepresentable {
    let scheme: ColorScheme?

    final class Setter: UIView {
        var style = UIUserInterfaceStyle.unspecified {
            didSet {
                guard style != oldValue, window != nil else { return }
                wait?.cancel()
                wait = Task { [weak self] in
                    try? await Task.sleep(for: Self.fade)
                    guard !Task.isCancelled, let self else { return }
                    window?.overrideUserInterfaceStyle = style
                }
            }
        }
        /// The system looks at what is behind the clock when the appearance changes, and again soon after. While
        /// a dark sky still fades it goes back to white, and stays so on the light one that follows.
        private static let fade = Duration.milliseconds(400)
        private var wait: Task<Void, Never>?

        override func willMove(toWindow new: UIWindow?) {
            super.willMove(toWindow: new)
            window?.overrideUserInterfaceStyle = .unspecified
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            window?.overrideUserInterfaceStyle = style
        }
    }

    func makeUIView(context: Context) -> Setter {
        let view = Setter()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Setter, context: Context) {
        view.style = UIUserInterfaceStyle(scheme)
    }
}

/// Reads the appearance from the scene, which is around the window and does not follow it.
private struct DeviceAppearance: UIViewRepresentable {
    @Binding var scheme: ColorScheme

    /// Known before the first picture, so that nothing flashes in the wrong colours.
    static var current: ColorScheme {
        let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first
        return ColorScheme(scene?.traitCollection.userInterfaceStyle ?? .light) ?? .light
    }

    final class Reader: UIView {
        var changed: ((ColorScheme) -> Void)?
        private var registration: (any UITraitChangeRegistration, UIWindowScene)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let (registration, scene) = registration { scene.unregisterForTraitChanges(registration) }
            registration = nil
            guard let scene = window?.windowScene else { return }
            let token = scene.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
                [weak self] (scene: UIWindowScene, _: UITraitCollection) in
                self?.report(scene)
            }
            registration = (token, scene)
            report(scene)
        }

        private func report(_ scene: UIWindowScene) {
            if let scheme = ColorScheme(scene.traitCollection.userInterfaceStyle) { changed?(scheme) }
        }
    }

    func makeUIView(context: Context) -> Reader {
        let view = Reader()
        view.isUserInteractionEnabled = false
        let scheme = $scheme
        // Not during the view update that puts it there.
        view.changed = { new in Task { if scheme.wrappedValue != new { scheme.wrappedValue = new } } }
        return view
    }

    func updateUIView(_ view: Reader, context: Context) {}
}
#endif
