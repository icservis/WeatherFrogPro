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
        modifier(RimPage())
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

private struct RimPage: ViewModifier {
    @Environment(\.rimLag) private var lag

    func body(content: Content) -> some View {
        // Outside the space, so that for the layers it is a page pulled down by as much.
        content.coordinateSpace(.named(RimPageSpace())).offset(y: lag)
    }
}

private struct RimWindow: ViewModifier {
    private struct Stand: Equatable {
        /// The system's inset, and how far the page has been pulled down with it.
        let inset, depth: CGFloat
    }

    @State private var drop: CGFloat = 0
    @State private var lag: CGFloat = 0
    /// The system has taken its inset back, and the page has not moved since.
    @State private var isReleased = false

    func body(content: Content) -> some View {
        content
            .environment(\.rimDrop, drop)
            .environment(\.rimLag, lag)
            .onScrollGeometryChange(for: Stand.self) {
                Stand(inset: $0.contentInsets.top, depth: max(0, -$0.contentOffset.y))
            } action: { old, new in
                drop = new.inset
                if new.inset < old.inset { isReleased = true }
                if isReleased, new.depth != old.depth {
                    isReleased = false
                    if new.depth == 0, old.depth > 8 { glide(from: old.depth) }
                }
            }
    }

    /// Without a `ScrollTargetBehavior` the system lets a page glide home once the new weather is there. With one it
    /// sets the page there in a single step.
    private func glide(from depth: CGFloat) {
        lag = depth
        Task { withAnimation(.smooth(duration: 0.35)) { lag = 0 } }
    }
}

extension EnvironmentValues {
    /// A page that was pulled down stays lower while it waits for new weather, by an inset of the system that no
    /// coordinate space tells: what is held would go down with it, and leave the paper bare above the sky.
    @Entry var rimDrop: CGFloat = 0
    /// How far a page that the system has put back to its top still hangs down, on its way there.
    @Entry fileprivate var rimLag: CGFloat = 0
}

extension GeometryProxy {
    /// Points scrolled. The effects of the layers around cancel out, because both spaces see them.
    nonisolated fileprivate var scrolled: CGFloat {
        frame(in: .named(RimPageSpace())).minY - frame(in: .scrollView(axis: .vertical)).minY
    }
}
