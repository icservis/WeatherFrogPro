#if os(iOS)
import SwiftUI

extension View {
    /// For a button that does not grow with the text. In the largest sizes a finger that stays on it shows it large,
    /// and presses it when it lifts there. By itself the system's large sign keeps such a touch from the button.
    /// Inside `disabled`, not around it.
    func largeSign(_ sign: some View, action: @escaping () -> Void) -> some View {
        modifier(LargeSign(sign: sign, action: action))
    }
}

private struct LargeSign<Sign: View>: ViewModifier {
    let sign: Sign
    let action: () -> Void

    @State private var size = CGSize.zero
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .accessibilityShowsLargeContentViewer { sign }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(HeldPress(size: size, isEnabled: isEnabled, action: action))
    }
}

/// The touches that the large sign takes, and no other: those reach the button. A finger that moves away before the
/// sign is there scrolls the page or pulls the sheet.
private struct HeldPress: UIGestureRecognizerRepresentable {
    let size: CGSize
    let isEnabled: Bool
    let action: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            UILargeContentViewerInteraction.isEnabled
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        // After as long the large sign comes.
        press.minimumPressDuration = 0.15
        press.cancelsTouchesInView = false
        press.delegate = context.coordinator
        press.isEnabled = isEnabled
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        press.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        guard press.state == .ended, CGRect(origin: .zero, size: size).contains(context.converter.localLocation)
        else { return }
        action()
    }
}
#endif
