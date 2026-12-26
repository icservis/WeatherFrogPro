import SwiftUI
import WeatherFrogKit

/// Takes the arrow keys for the map that it lies behind. MapKit's own view takes none.
struct MapKeys: View {
    /// How far the middle of the map goes, in points.
    let move: (CGSize) -> Void

    var body: some View {
        Color.clear
            .focusable(interactions: .edit)
            .focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
                let (x, y) = switch press.key {
                case .leftArrow: (-1, 0)
                case .rightArrow: (1, 0)
                case .upArrow: (0, -1)
                default: (0, 1)
                }
                move(MapStep.way(x: x, y: y, isLong: press.modifiers.contains(.shift)))
                return .handled
            }
            .accessibilityHidden(true)
    }
}

/// Inside the edge of the map, while the keys move it.
struct MapFocusRing: View {
    let isOn: Bool
    let palette: Palette

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
            .strokeBorder(Color(palette.blue), lineWidth: 3)
            .opacity(isOn ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if os(macOS)
/// Lets a place on the map be dragged with the map under it. On a Mac a button keeps the drag for itself.
struct MapHold: ViewModifier {
    let isOn: Bool
    /// How far it was dragged since it was taken, and `nil` at the end.
    let drag: (CGSize?) -> Void

    func body(content: Content) -> some View {
        content
            .pointerStyle(isOn ? .link : nil)
            .highPriorityGesture(
                DragGesture(minimumDistance: 5, coordinateSpace: .global)
                    .onChanged { drag($0.translation) }
                    .onEnded { _ in drag(nil) },
                isEnabled: isOn)
    }
}
#endif
