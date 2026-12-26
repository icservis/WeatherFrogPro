#if SAMPLE_WEATHER
import SwiftUI

/// Says that the weather is made up, over the buttons at the foot, where it pushes nothing away.
struct SampleLabel: View {
    var font = Font.footnote

    var body: some View {
        Text("Sample, not real weather", comment: "Banner of a test build.")
            .font(font.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.vertical, 6)
            .padding(.horizontal, 13)
            // Not the system's yellow, which turns dark under Increase Contrast, behind black words.
            .background(Color(red: 1, green: 0.8, blue: 0), in: .capsule)
            // A test build's sign must not cover the weather.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .allowsHitTesting(false)
    }
}
#endif
