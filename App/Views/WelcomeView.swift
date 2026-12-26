import SwiftUI

/// The first start, when there is no place at all.
struct WelcomeView: View {
    let window: WindowState
    let location: LocationModel

    var body: some View {
        #if os(iOS)
        NavigationStack {
            page.toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { window.isShowingSettings = true }
                }
            }
        }
        #else
        page
        #endif
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: 16) {
                WaitingFrog()
                    .opacity(window.isFrogOnSheet ? 0 : 1)
                Text("Pick a town, and the frog will tell you its weather.")
                    .font(.title3)
                    .multilineTextAlignment(.center)
                Button { window.isFinding = true } label: { ProminentTitle("Find a town") }
                    .buttonStyle(.borderedProminent)
                LocationPrompt(location: location)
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
