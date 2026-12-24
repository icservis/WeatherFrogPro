#if SAMPLE_WEATHER
import SwiftUI

struct SampleBanner: View {
    var body: some View {
        Label("Sample, not real weather", systemImage: "exclamationmark.triangle.fill")
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(.black)
            .padding(.vertical, 8)
            .padding(.horizontal)
            .frame(maxWidth: .infinity)
            // Not the system's yellow, which turns dark under Increase Contrast, behind black words.
            .background(Color(red: 1, green: 0.8, blue: 0), ignoresSafeAreaEdges: [])
            // A test build's sign must not push the weather off the screen.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
#endif
