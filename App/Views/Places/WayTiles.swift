import SwiftUI
import WeatherFrogKit

/// The two ways on from the list of places that open a page of their own, as little pictures: the map and the road.
///
/// They stand side by side and equally wide. Words too large for that get a row each, with the picture before them.
struct WayTiles: View {
    let palette: Palette
    /// How high the picture is, and at least the words under it.
    let picture: CGFloat
    let words: CGFloat
    var gap: CGFloat = 10
    var font: Font = .body
    let showMap: () -> Void
    let showRoad: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: gap) { tiles(.above(hasArrow: true)) }
            HStack(spacing: gap) { tiles(.above(hasArrow: false)) }
            VStack(spacing: gap) { tiles(.before) }
        }
        .font(font.weight(.semibold))
        .buttonStyle(WayTileStyle(palette: palette))
    }

    @ViewBuilder private func tiles(_ stand: WayTileStand) -> some View {
        let map = Text("On a map", comment: "Under a little picture of a map: the button that opens the real one.")
        let road = Text("On the road", comment: "A button under the list of places that opens the weather on a drive.")
        Button(action: showMap) {
            WayTile(title: map, other: road, stand: stand, picture: picture, words: words, palette: palette) {
                MapPicture(palette: palette)
            }
        }
        // Without the picture the short words do not say enough.
        .accessibilityLabel("Choose on a map")
        .accessibilityInputLabels([map, Text("Choose on a map")])
        Button(action: showRoad) {
            WayTile(title: road, other: map, stand: stand, picture: picture, words: words, palette: palette) {
                RoadPicture(palette: palette)
            }
        }
        .accessibilityLabel(road)
    }
}

/// Where the picture stands: above the words, or before them in a row.
private enum WayTileStand {
    case above(hasArrow: Bool), before
}

private struct WayTile<Picture: View>: View {
    let title: Text
    /// The words of the other one, for which this one is as wide.
    let other: Text
    let stand: WayTileStand
    let picture: CGFloat
    let words: CGFloat
    let palette: Palette
    @ViewBuilder let content: Picture

    private static var rowPicture: CGFloat { 84 }

    var body: some View {
        switch stand {
        case .above(let hasArrow):
            VStack(spacing: 0) {
                content.frame(height: picture).frame(maxWidth: .infinity).clipped()
                HStack(spacing: 4) {
                    ZStack(alignment: .leading) {
                        other.hidden()
                        title
                    }
                    .fixedSize()
                    Spacer(minLength: 0)
                    if hasArrow { arrow }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 2)
                .frame(minHeight: words)
            }
        case .before:
            HStack(spacing: 8) {
                title.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                arrow
            }
            .padding(.vertical, 8)
            .padding(.leading, Self.rowPicture + 14)
            .padding(.trailing, 14)
            .frame(minHeight: 56)
            .background(alignment: .leading) { content.frame(width: Self.rowPicture).clipped() }
        }
    }

    private var arrow: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(palette.ink2))
    }
}

/// A card that lies on the sheet, with a line around it for more contrast.
private struct WayTileStyle: ButtonStyle {
    let palette: Palette

    private static let shape = RoundedRectangle(cornerRadius: 22)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .tracking(-0.25)
            .foregroundStyle(Color(palette.ink))
            .background { ground }
            .clipShape(Self.shape)
            .overlay {
                if let outline = palette.outline {
                    Self.shape.strokeBorder(Color(outline), lineWidth: 1.5).allowsHitTesting(false)
                }
            }
            .contentShape(Self.shape)
            .shadow(color: .black.opacity(palette.isDark ? 0.4 : 0.13), radius: 10, y: 5)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }

    /// White on the light paper. In the dark as light as the field for the search beside it.
    @ViewBuilder private var ground: some View {
        if palette.isDark {
            Color(palette.paper).overlay(Color(palette.well).opacity(palette.wellOpacity))
        } else {
            Color.white
        }
    }
}
