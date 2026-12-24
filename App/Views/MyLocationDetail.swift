import SwiftUI

/// Beside the list while "My location" is chosen and there is no position yet.
struct MyLocationDetail: View {
    let location: LocationModel
    let window: WindowState

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                LocationPrompt(location: location)
                Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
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
        .navigationTitle("My location")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
