import SwiftUI

struct WaitingFrogView: View {
    var body: some View {
        Image(.waitingFrog)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 240, maxHeight: 300)
            .accessibilityLabel(Text("Frog waiting"))
    }
}
