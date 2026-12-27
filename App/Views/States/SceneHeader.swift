import SwiftUI

/// The name of the place and a sentence in large type, where Today has its words.
struct SceneHeader: View {
    let words: SceneWords
    let stage: Stage
    let palette: Palette

    var body: some View {
        let motion = Motion(stage: stage)
        VStack(alignment: .leading, spacing: 0) {
            if let name = words.name {
                Text(verbatim: name)
                    .font(.title2.weight(.semibold))
                    .tracking(-0.44)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 1.7)
            }
            if let sentence = words.sentence {
                BalancedLines {
                    Text(verbatim: sentence)
                        .font(.title.weight(.semibold))
                        .tracking(-0.7)
                }
                .accessibilityAddTraits(words.name == nil ? .isHeader : [])
                .padding(.top, words.name == nil ? 2 : 4)
                .follows(isNested: true) { Pose(opacity: motion.words($0)) }
                // Another sentence fades in, its letters do not move about.
                .id(sentence)
                .transition(.tellsNext)
            }
        }
        .foregroundStyle(Color(palette.words))
        .padding(.trailing, words.hasButton ? 56 : 0)
        .frame(width: stage.size.width - 2 * Stage.margin, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .follows { motion.header($0) }
    }
}

/// Sets a text in as few lines as it needs, and these about equally long, so that no word is left alone.
struct BalancedLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let width = narrowest(text, within: proposal.width ?? .infinity)
        return text.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        guard let text = subviews.first else { return }
        let width = narrowest(text, within: proposal.width ?? bounds.width)
        text.place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: nil))
    }

    /// The least width at which the text is no higher than at the whole one.
    private func narrowest(_ text: LayoutSubview, within width: CGFloat) -> CGFloat {
        guard width.isFinite else { return width }
        func height(_ width: CGFloat) -> CGFloat {
            text.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        let least = height(width)
        guard least > height(.infinity) + 1 else { return width }
        var (tooNarrow, enough) = (width / 2, width)
        while enough - tooNarrow > 1 {
            let middle = (tooNarrow + enough) / 2
            if height(middle) > least + 1 { tooNarrow = middle } else { enough = middle }
        }
        return enough.rounded(.up)
    }
}
