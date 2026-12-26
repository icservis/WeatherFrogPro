import SwiftUI

/// Where something is too wide for the page, all of it takes the next smaller text size together. With
/// `minimumScaleFactor` each text would shrink alone, and neighbours would no longer match.
struct OneTextSize<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(sizes, id: \.self) { content.dynamicTypeSize($0) }
        }
    }

    /// The person's own size first, then the smaller ones. Three parts of a day in Czech need six of them on the
    /// narrowest phone.
    private var sizes: [DynamicTypeSize] {
        DynamicTypeSize.allCases.filter { $0 <= typeSize }.suffix(7).reversed()
    }
}
