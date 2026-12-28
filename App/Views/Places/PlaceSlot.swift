import SwiftUI
import WeatherFrogKit

/// The place of a strip in the list: the strip itself, and under it, once that is pushed aside, what can be done.
struct PlaceSlot: View {
    let strip: PlaceStripPlan
    /// What can be seen of a strip with two lines.
    let height: CGFloat
    /// Of the page, for the paper under a pushed strip.
    let palette: Palette
    let isEditing: Bool
    let isFrogAway: Bool
    let desk: PlaceDesk
    let slide: Animation?
    /// Set in a wide window.
    var stand: ColumnStand?
    var edit: (() -> Void)?
    let tap: () -> Void
    let act: (PlaceAction) -> Void
    /// Up is -1, down is 1.
    let steps: Set<Int>
    let step: (Int) -> Void
    /// The points a finger has moved it by, or `nil` once it lets go.
    let drag: (CGFloat?) -> Void

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let isPushed = desk.pushedID == strip.id
        let isDragged = desk.draggedID == strip.id
        // `offset` turns around by itself where the language runs from the right, a finger does not.
        let side: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        ZStack(alignment: .topTrailing) {
            if isPushed { behind }
            PlaceStrip(
                strip: strip, height: height, isEditing: isEditing, isFrogAway: isFrogAway, tap: tap, act: act,
                steps: steps, step: step, drag: drag, isLifted: isDragged, stand: stand, edit: edit)
                .anchorPreference(key: OpenStrip.self, value: .bounds) { strip.isOpen ? $0 : nil }
                .offset(x: isPushed ? -desk.push : 0)
                .pans(isPulled ? pull(side) : push(side), isEnabled: !isEditing && !strip.actions.isEmpty)
        }
        .offset(y: isDragged ? desk.dragTop - (desk.order?.top(of: strip.id) ?? 0) : 0)
        // It stays under the finger, while the others make room.
        .transaction { if isDragged { $0.animation = nil } }
    }

    private var behind: some View {
        PaperSheet(palette: palette)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 0) {
                    ForEach(strip.actions, id: \.self) { action in
                        Button {
                            desk.closePush(animation: slide)
                            act(action)
                        } label: {
                            VStack(spacing: 5) {
                                Image(systemName: action.symbol).font(.system(size: 20)).frame(height: 24)
                                Text(action.name)
                                    .font((stand == nil ? Font.footnote : .wide(.footnote)).weight(.medium))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .frame(minWidth: Self.actionWidth - Self.actionsEnd / CGFloat(strip.actions.count))
                            .frame(height: height)
                            .contentShape(.rect)
                        }
                        .buttonStyle(FadingButtonStyle())
                    }
                }
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Color(palette.ink))
                .padding(.trailing, Self.actionsEnd)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { desk.actionsWidth = $0 }
            }
    }

    /// With its share of the air at the end.
    private static let actionWidth: CGFloat = 84
    private static let actionsEnd: CGFloat = 8

    /// A mouse scrolls with its wheel. What it takes up or down in the narrow list is the strip itself, without a
    /// button that changes the list first.
    private var isPulled: Bool {
        #if os(macOS)
        stand != nil && !steps.isEmpty
        #else
        false
        #endif
    }

    private func pull(_ side: CGFloat) -> TouchPan {
        let push = push(side)
        return TouchPan { way in
            desk.draggedID == strip.id || !TouchPan.isSideways(way) || push.begins(way)
        } changed: { moved in
            let way = CGVector(dx: moved.width, dy: moved.height)
            if desk.draggedID == strip.id || desk.pushedID != strip.id && !TouchPan.isSideways(way) {
                drag(moved.height)
            } else {
                push.changed(moved)
            }
        } ended: { end in
            if desk.draggedID == strip.id { drag(nil) } else { push.ended(end) }
        }
    }

    private func push(_ side: CGFloat) -> TouchPan {
        // The other way as well, though it only puts the strip back: else it would be a tap, and open the place.
        TouchPan(begins: TouchPan.isSideways) { moved in
            guard moved.width * side < 0 || desk.pushedID == strip.id else { return }
            desk.push(
                strip.id, by: moved.width * side, usualWidth: CGFloat(strip.actions.count) * Self.actionWidth)
        } ended: { end in
            guard desk.pushedID == strip.id else { return }
            desk.endPush(speed: end.map { $0.speed.dx * side }, animation: slide)
        }
    }
}

struct FadingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// The paper of a heading, of the end of the list and of what lies under a pushed strip.
struct PaperSheet: View {
    let palette: Palette
    /// A place without weather, whose edge is lit instead of its sky.
    var isLit = false

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        ZStack(alignment: .top) {
            shape.fill(Color(palette.paper))
            if isLit {
                LinearGradient(
                    colors: [Color(palette.lit).opacity(0.8), Color(palette.lit).opacity(0)],
                    startPoint: .top, endPoint: .bottom)
                    .frame(height: 70)
            }
            RimLight(shape: shape, isDark: palette.isDark)
            if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
        }
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}
