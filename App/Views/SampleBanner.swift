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
            .background(.yellow, ignoresSafeAreaEdges: [])
    }
}
#endif
