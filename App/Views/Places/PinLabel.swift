import SwiftUI

/// Pins a place, or says that it is pinned.
struct PinLabel: View {
    let isPinned: Bool

    var body: some View {
        Label { Self.title(isPinned: isPinned) } icon: { Image(systemName: isPinned ? "pin.fill" : "pin") }
    }

    static func title(isPinned: Bool) -> Text {
        isPinned
            ? Text("place.isPinned", comment: "State of a pin button after the place has been pinned.")
            : Text("Pin", comment: "Button that pins a place to the list, a verb.")
    }
}
