import SwiftUI

struct FrogView: View {
    let isAwake: Bool

    var body: some View {
        Image(isAwake ? .frogOpen : .frogClosed)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 320)
            .accessibilityLabel(isAwake
                ? Text("Frog on a branch, eyes open")
                : Text("Frog on a branch, asleep"))
    }
}
