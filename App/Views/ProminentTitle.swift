import SwiftUI

/// The title of a prominent button. The colour that screens inherit would be hard to read on the tint.
struct ProminentTitle: View {
    let title: LocalizedStringResource

    @Environment(\.isEnabled) private var isEnabled
    #if os(macOS)
    @Environment(\.appearsActive) private var appearsActive
    #endif

    init(_ title: LocalizedStringResource) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .foregroundStyle(isOnTint ? Color(.page) : Color(.ink))
    }

    /// A button that cannot be pressed has no tint, and the Mac takes it away in a window that is not in front.
    private var isOnTint: Bool {
        #if os(macOS)
        isEnabled && appearsActive
        #else
        isEnabled
        #endif
    }
}
