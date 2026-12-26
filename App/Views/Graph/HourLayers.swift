import SwiftUI

extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    /// The content that moves. Its own place in the scroll view is the offset.
    static var hours: NamedCoordinateSpace { .named("hours") }
}

extension View {
    /// Keeps the middle of something small on the hour that is read.
    /// - Parameter height: of the line at an hour with its fraction.
    func staysAtHour(_ road: HourRoad, height: @escaping @Sendable (CGFloat) -> CGFloat) -> some View {
        visualEffect { mark, space in
            let hour = road.place(at: space.bounds(of: .scrollView)?.minX ?? 0)
            return mark.offset(x: road.x(of: hour) - space.size.width / 2, y: height(hour) - space.size.height / 2)
        }
    }

    /// A word over the hours: whole at rest or not there.
    /// - Parameter seen: the first and the last hour at which it is whole.
    func isSeen(_ seen: ClosedRange<Int>, on road: HourRoad) -> some View {
        visualEffect { word, space in
            let offset = (space.bounds(of: .scrollView)?.minX ?? 0) + space.frame(in: .hours).minX
            return word.opacity(road.share(of: seen, at: offset))
        }
    }

    /// Something as wide as the window that the hours pass by. It lies at the start of the content.
    func staysInWindow() -> some View {
        visualEffect { mark, space in mark.offset(x: space.bounds(of: .scrollView)?.minX ?? 0) }
    }
}

/// What moves with the hours under a mask that stays. As wide as the content, so that it can lie in the strip
/// like everything else; the mask, as wide as the window, follows the offset.
struct HourRows<Rows: View, Mask: View>: View {
    let road: HourRoad
    let height: CGFloat
    @ViewBuilder let rows: Rows
    @ViewBuilder let mask: Mask

    var body: some View {
        rows
            .frame(width: road.content, height: height)
            .mask(alignment: .topLeading) {
                mask
                    .frame(width: road.window, height: height)
                    .staysInWindow()
            }
    }
}
