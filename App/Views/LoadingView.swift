import SwiftUI

struct LoadingView: View {
    let isSlow: Bool
    let tryAgain: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            WaitingFrogView()
            if isSlow {
                Text("The weather service is not answering. Check your internet connection.")
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again", action: tryAgain)
                    .buttonStyle(.bordered)
            } else {
                Text("Loading the weather…")
            }
        }
        .padding()
    }
}
