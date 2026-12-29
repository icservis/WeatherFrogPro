import SwiftUI

/// The times and names under the line of the drive. A time stands under its stop, a name has the room that the ones
/// beside it leave.
struct RoadNameRow: Layout {
    /// Of their stops. First come all times, then all names in the same order. In a mirrored line the places go from
    /// right to left.
    let places: [CGFloat]

    private static let air: CGFloat = 1

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let (times, names) = parts(subviews)
        return CGSize(
            width: proposal.replacingUnspecifiedDimensions().width, height: height(times) + Self.air + height(names))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let (times, names) = parts(subviews)
        for (time, place) in zip(times, places) {
            let middle = RoadThinning.middle(place, in: bounds.width)
            time.place(at: CGPoint(x: bounds.minX + middle, y: bounds.minY), anchor: .top, proposal: .unspecified)
        }
        let order = places.indices.sorted { places[$0] < places[$1] }
        // A point more, or a rounding would cut a name that fits.
        let wanted = order.map { names[names.startIndex + $0].sizeThatFits(.unspecified).width + 1 }
        let rooms = RoadThinning.rooms(order.map { places[$0] }, wanted: wanted, in: bounds.width)
        for (index, room) in zip(order, rooms) {
            names[names.startIndex + index].place(
                at: CGPoint(x: bounds.minX + (room.lowerBound + room.upperBound) / 2, y: bounds.maxY), anchor: .bottom,
                proposal: ProposedViewSize(width: room.upperBound - room.lowerBound, height: nil))
        }
    }

    private func parts(_ subviews: Subviews) -> (times: Subviews.SubSequence, names: Subviews.SubSequence) {
        (subviews.prefix(places.count), subviews.dropFirst(places.count))
    }

    private func height(_ parts: Subviews.SubSequence) -> CGFloat {
        parts.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
    }
}
