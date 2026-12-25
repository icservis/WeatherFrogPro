import SwiftUI

extension View {
    /// Stands where `pose` says for the points scrolled, without a body call while scrolling.
    ///
    /// The view lies in the scrolled content, inside `rimPage()`, and is held against the scrolling.
    /// - Parameter isNested: already carried along by a layer that follows.
    func follows(isNested: Bool = false, _ pose: @escaping @Sendable (CGFloat) -> Pose) -> some View {
        modifier(Follows(isNested: isNested, pose: pose))
    }

    /// Marks the scrolled content in which layers follow.
    func rimPage() -> some View {
        coordinateSpace(.named(RimPageSpace()))
    }
}

private struct Follows: ViewModifier {
    let isNested: Bool
    let pose: @Sendable (CGFloat) -> Pose

    func body(content: Content) -> some View {
        content.visualEffect { [isNested, pose] layer, proxy in
            let scrolled = proxy.scrolled
            let pose = pose(scrolled)
            return layer
                .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .topLeading)
                .offset(x: pose.x, y: pose.y + (isNested ? 0 : scrolled))
                .opacity(pose.opacity)
        }
    }
}

private struct RimPageSpace: Hashable {}

extension GeometryProxy {
    /// Points scrolled. The effects of the layers around cancel out, because both spaces see them.
    nonisolated fileprivate var scrolled: CGFloat {
        frame(in: .named(RimPageSpace())).minY - frame(in: .scrollView(axis: .vertical)).minY
    }
}
