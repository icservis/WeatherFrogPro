import SwiftUI

/// Takes VoiceOver here when it comes, once the sheet stands still: before that it is not found.
struct RoadSpoken: ViewModifier {
    var isOn = true

    /// Until the sheet stands.
    static let rest = Duration.milliseconds(600)

    @AccessibilityFocusState private var isSpoken: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($isSpoken)
            .task {
                guard isOn else { return }
                try? await Task.sleep(for: Self.rest)
                if !Task.isCancelled { isSpoken = true }
            }
    }
}
