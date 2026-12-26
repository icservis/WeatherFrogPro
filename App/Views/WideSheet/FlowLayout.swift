import SwiftUI

/// Things of different width that follow each other, line after line.
struct FlowLayout: Layout {
    var gap: CGFloat
    /// Between two lines.
    var air: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let places = places(subviews, width: width)
        let right = places.map(\.maxX).max() ?? 0
        return CGSize(width: width.isFinite ? width : right, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, places(subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size))
        }
    }

    private func places(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        let most = ProposedViewSize(width: width, height: nil)
        let sizes = subviews.map { subview in
            let own = subview.sizeThatFits(.unspecified)
            return own.width > width ? subview.sizeThatFits(most) : own
        }
        var y: CGFloat = 0
        return Flow.rows(sizes.map(\.width), gap: gap, width: width).flatMap { row in
            var x: CGFloat = 0
            defer { y += (row.map { sizes[$0].height }.max() ?? 0) + air }
            return row.map { index in
                defer { x += sizes[index].width + gap }
                return CGRect(origin: CGPoint(x: x, y: y), size: sizes[index])
            }
        }
    }
}
