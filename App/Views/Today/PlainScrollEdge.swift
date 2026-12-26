import SwiftUI

extension View {
    /// Switches off the blur that scroll views from iOS 26 on draw near the clock. Here that is the header,
    /// which never scrolls away. A scroll view inside another one needs it too.
    @ViewBuilder func plainScrollEdge() -> some View {
        if #available(iOS 26, macOS 26, *) {
            scrollEdgeEffectHidden(true, for: .all)
        } else {
            self
        }
    }
}
