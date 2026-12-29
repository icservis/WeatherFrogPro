import SwiftUI
import WeatherFrogKit

/// The cross, and beside it the capsule with the destination.
struct RoadHead: View {
    let state: RoadPageState
    let content: RoadPageState.Content
    let wayOut: RoadWayOut
    let stage: RoadStage
    let palette: Palette
    let actions: RoadActions
    let leave: () -> Void
    /// The words of the capsule with the air around them.
    let measured: (CGSize) -> Void

    @Environment(\.weatherFormat) private var format

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoadCross(wayOut: wayOut, palette: palette, action: leave)
                .offset(x: stage.close.minX, y: stage.close.minY)
            if let name {
                RoadCapsule(
                    name: name, length: length, size: stage.capsule.size, palette: palette,
                    action: { actions.show(.start) }, measured: measured)
                    .offset(x: stage.capsule.minX, y: stage.capsule.minY)
            }
        }
        .frame(width: stage.size.width, alignment: .topLeading)
        // Always a group, or the cross is said to reach over the capsule once that has come.
        .accessibilityElement(children: .contain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// The fields say it themselves.
    private var name: String? {
        switch content {
        case .ends: nil
        case .search: state.to?.name
        case .drive: state.drive.map { PlaceText.name($0.to) }
        }
    }

    /// Only together with the road on the map, as Apple asks.
    private var length: RoadLength? {
        content == .drive ? state.drive.map { RoadLength($0.trip.road, format) } : nil
    }
}

/// Escape does the same.
private struct RoadCross: View {
    let wayOut: RoadWayOut
    let palette: Palette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            sign
                .labelStyle(.iconOnly)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: RoadStage.button, height: RoadStage.button)
                .modifier(RoadHeadGround(palette: palette, shape: .circle))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        #if os(iOS)
        .largeSign(sign, action: action)
        #else
        .help(title)
        #endif
    }

    private var title: Text {
        wayOut == .close ? Text("Close", comment: "Spoken for the cross that closes a page.") : Text("Cancel")
    }

    private var sign: some View { Label { title } icon: { Image(systemName: "xmark") } }
}

private struct RoadCapsule: View {
    let name: String
    let length: RoadLength?
    let size: CGSize
    let palette: Palette
    let action: () -> Void
    let measured: (CGSize) -> Void

    private static let air = CGSize(width: 18, height: 3)

    var body: some View {
        Button(action: action) {
            words
                // A long name gets a little smaller before it is cut.
                .minimumScaleFactor(0.75)
                .padding(.horizontal, Self.air.width)
                .frame(width: size.width, height: size.height)
                .modifier(RoadHeadGround(palette: palette, shape: RoadSign.shape))
                .contentShape(RoadSign.shape)
        }
        .buttonStyle(.plain)
        #if os(iOS)
        .largeSign(Text(verbatim: [name, length?.text].compactMap(\.self).joined(separator: "\n")), action: action)
        #endif
        .background {
            words
                .fixedSize()
                .padding(.horizontal, Self.air.width)
                .padding(.vertical, Self.air.height)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { measured($0) }
                .hidden()
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: length?.spoken ?? ""))
        .accessibilityHint(Text(
            "Choose another drive", comment: "Hint for the button with the destination over the map with the road."))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }

    private var words: some View {
        VStack(spacing: 0) {
            Text(verbatim: name).roadFont(.body, .semibold)
            if let length {
                Text(verbatim: length.text)
                    .roadFont(.caption)
                    .foregroundStyle(Color(palette.ink2))
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color(palette.ink))
    }
}

/// Not glass, so that it can be read on any map.
private struct RoadHeadGround<Shape: InsettableShape>: ViewModifier {
    let palette: Palette
    let shape: Shape

    @Environment(\.accessibilityReduceTransparency) private var isSolid

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color(palette.ink))
            .background(palette.headGround(isSolid: isSolid), in: shape)
            .overlay {
                if let outline = palette.outline { shape.strokeBorder(Color(outline), lineWidth: 1.5) }
            }
            .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
    }
}
