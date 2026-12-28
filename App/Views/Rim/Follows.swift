import SwiftUI

extension View {
    /// Stands where `pose` says for the points scrolled, without a body call while scrolling.
    ///
    /// The view lies in the scrolled content, inside `rimPage()`, and is held against the scrolling of a `rimWindow()`.
    /// - Parameter isNested: already carried along by a layer that follows.
    func follows(isNested: Bool = false, _ pose: @escaping @Sendable (CGFloat) -> Pose) -> some View {
        modifier(Follows(isNested: isNested, pose: pose))
    }

    /// Marks the scrolled content in which layers follow.
    func rimPage() -> some View {
        coordinateSpace(.named(RimPageSpace()))
    }

    /// For the scroll view itself: tells its layers how far down the system pushes its content.
    func rimWindow() -> some View {
        modifier(RimWindow())
    }
}

private struct Follows: ViewModifier {
    let isNested: Bool
    let pose: @Sendable (CGFloat) -> Pose

    @Environment(\.rimDrop) private var drop

    func body(content: Content) -> some View {
        content.visualEffect { [isNested, pose, drop] layer, proxy in
            let scrolled = proxy.scrolled - drop
            let pose = pose(scrolled)
            return layer
                .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .topLeading)
                .offset(x: pose.x, y: pose.y + (isNested ? 0 : scrolled))
                .opacity(pose.opacity)
        }
    }
}

private struct RimPageSpace: Hashable {}

private struct RimWindow: ViewModifier {
    @State private var drop: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .environment(\.rimDrop, drop)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.top } action: { drop = $1 }
    }
}

extension EnvironmentValues {
    /// A page that was pulled down stays lower while it waits for new weather, by an inset of the system that no
    /// coordinate space tells: what is held would go down with it, and leave the paper bare above the sky.
    @Entry var rimDrop: CGFloat = 0
}

extension GeometryProxy {
    /// Points scrolled. The effects of the layers around cancel out, because both spaces see them.
    nonisolated fileprivate var scrolled: CGFloat {
        frame(in: .named(RimPageSpace())).minY - frame(in: .scrollView(axis: .vertical)).minY
    }
}
