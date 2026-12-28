import SwiftUI

/// A name and a note to it: on one line where both have room, otherwise under each other.
///
/// Not one arrangement or the other in `ViewThatFits`: once the note goes the name would be another view, and nothing
/// of the line could fade.
struct NotedName: Layout {
    /// The least between the two on one line.
    let spacing: CGFloat
    /// The note stands at the end of the line and not close to the name.
    var isSpread = false
    /// Each has a line, also where one has room for both.
    var isStacked = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arranged(subviews, in: proposal).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places = arranged(subviews, in: proposal).places
        for (subview, place) in zip(subviews, places) {
            subview.place(
                at: CGPoint(x: bounds.minX + place.at.x, y: bounds.minY + place.at.y), proposal: place.proposal)
        }
    }

    private typealias Placed = (at: CGPoint, proposal: ProposedViewSize)

    private func arranged(_ subviews: Subviews, in proposal: ProposedViewSize) -> (size: CGSize, places: [Placed]) {
        guard let name = subviews.first else { return (.zero, []) }
        let line = ProposedViewSize(width: proposal.width, height: nil)
        let note = subviews.dropFirst().first
        if let note, !isStacked {
            let (whole, aside) = (name.dimensions(in: .unspecified), note.dimensions(in: .unspecified))
            let least = whole.width + spacing + aside.width
            if least <= proposal.width ?? .infinity {
                let width = isSpread ? proposal.width ?? least : least
                let base = max(whole[.firstTextBaseline], aside[.firstTextBaseline])
                let (high, low) = (base - whole[.firstTextBaseline], base - aside[.firstTextBaseline])
                return (
                    CGSize(width: width, height: max(high + whole.height, low + aside.height)),
                    [
                        (CGPoint(x: 0, y: high), .unspecified),
                        (CGPoint(x: width - aside.width, y: low), .unspecified),
                    ])
            }
        }
        let first = name.sizeThatFits(line)
        guard let note else { return (first, [(.zero, line)]) }
        let second = note.sizeThatFits(line)
        return (
            CGSize(width: max(first.width, second.width), height: first.height + second.height),
            [(.zero, line), (CGPoint(x: 0, y: first.height), line)])
    }
}
