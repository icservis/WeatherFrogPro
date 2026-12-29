import SwiftUI

/// The sheet of the page without what lies on it: the paper, its shadow on the map, and the frog who holds the edge.
struct RoadPaper<Content: View>: View {
    let stage: RoadStage
    let palette: Palette
    /// Of the sheet, from the top of the window. Follows the finger.
    let edge: CGFloat
    /// Knows where the frog is, for a sheet that rises over this one and takes him along.
    let window: WindowState
    /// Begins at the edge and ends at the foot of the window.
    @ViewBuilder let content: Content

    var body: some View {
        let height = stage.size.height - edge
        let frog = stage.frog(edge: 0)
        content
            .frame(width: stage.sheet.width, height: max(0, height), alignment: .top)
            .foregroundStyle(Color(palette.ink))
            .tint(Color(palette.blue))
            .clipShape(.rect(
                topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
            .background(alignment: .top) {
                // Longer than the window, so that its foot is never seen.
                let size = CGSize(width: stage.sheet.width, height: height + 60)
                SheetPaper(size: size, palette: palette) { EmptyView() }
                    .shadow(color: .black.opacity(0.22), radius: 18, y: -3)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .topLeading) {
                LivingFrog(mood: .awake, size: frog.size)
                    .pageFrog(window)
                    .offset(x: frog.minX - stage.sheet.minX, y: frog.minY)
            }
            .offset(x: stage.sheet.minX, y: edge)
    }
}

/// Asked in every frame while the sheet moves. SwiftUI does not do that for values that are worked out from one that
/// moves.
struct RoadMoving<Page: View>: View, Animatable {
    var edge: CGFloat
    var opening: RoadOpening
    @ViewBuilder let page: (_ edge: CGFloat, _ opening: RoadOpening) -> Page

    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(edge, AnimatablePair(opening.open, opening.rest)) }
        set {
            edge = newValue.first
            opening = RoadOpening(open: newValue.second.first, rest: newValue.second.second)
        }
    }

    var body: some View { page(edge, opening) }
}
