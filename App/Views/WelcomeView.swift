import SwiftUI

/// The first start, when there is no place at all.
struct WelcomeView: View {
    let window: WindowState

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                WaitingFrogView()
                Text("Pick a town, and the frog will tell you its weather.")
                    .font(.title3)
                    .multilineTextAlignment(.center)
                Button { window.isFinding = true } label: {
                    // Not the ink of the page, which would be hard to read on the tint.
                    Text("Find a town")
                        .foregroundStyle(Color(.page))
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        #if SAMPLE_WEATHER
        .safeAreaInset(edge: .top, spacing: 0) { SampleBanner() }
        #endif
    }
}
