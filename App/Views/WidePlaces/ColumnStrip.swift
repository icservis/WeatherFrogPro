import SwiftUI
import WeatherFrogKit

/// How a strip of the list stands at the side of a wide window.
struct ColumnStand: Hashable {
    let column: PlacesColumn
    /// The page's colours, which the open strip has too while it is clear.
    let page: Palette
    /// It is the open one, and the page's own sky shows through it.
    var isClear = false
    /// The strip after it is clear.
    var isCut = false
    /// The arrow keys have reached it.
    var isMarked = false
    /// Not held up over the list.
    var isOnList = true
}

/// The name of a place and its weather.
struct ColumnWords: View {
    let strip: PlaceStripPlan
    let soft: Color
    /// What can be seen of the list, or `nil` for a strip that is not on it.
    let sight: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                if strip.isHere { Image(systemName: "location.fill").font(.system(size: 14)).drawnInItsColour() }
                Text(verbatim: strip.name).wideText(.title3, weight: .semibold)
            }
            .modifier(WholeLine(sight: sight))
            if let area = strip.area {
                Text(verbatim: area).wideText(.subheadline, weight: .medium).modifier(WholeLine(sight: sight))
            }
            Text(verbatim: strip.line).wideText(.subheadline, weight: .medium).foregroundStyle(soft)
                .modifier(WholeLine(sight: sight))
        }
    }
}

/// See `PlacesColumn.opacity(ofLine:sight:)`.
struct WholeLine: ViewModifier {
    let sight: CGFloat?

    func body(content: Content) -> some View {
        content.visualEffect { [sight] layer, proxy in
            layer.opacity(sight.map {
                PlacesColumn.opacity(ofLine: proxy.frame(in: .scrollView(axis: .vertical)).maxY, sight: $0)
            } ?? 1)
        }
    }
}

/// The title of a group on its band of paper.
struct ColumnBand: View {
    let heading: PlacesPlan.Heading
    let column: PlacesColumn
    let palette: Palette
    let isCut: Bool

    var body: some View {
        ColumnTitle(heading: heading)
            .foregroundStyle(Color(palette.ink2))
            .padding(.top, PlacesColumn.bandTop)
            .padding(.horizontal, PlacesColumn.margin)
            .padding(.leading, column.lead)
            .frame(
                maxWidth: .infinity, minHeight: column.bandHeight + PlacesPlan.lap, maxHeight: nil,
                alignment: .topLeading)
            .modifier(WholeWords(top: PlacesColumn.bandTop, foot: 8, sight: column.sight))
            .background { PaperSheet(palette: palette) }
            .modifier(ColumnEdge(isCut: isCut))
    }
}

struct ColumnTitle: View {
    let heading: PlacesPlan.Heading

    var body: some View {
        Text(heading.name)
            .wideText(.subheadline, weight: .semibold)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The words on a sheet of the list are whole or gone, without a body call while scrolling.
struct WholeWords: ViewModifier {
    /// From the sheet's edge down to them, and from where they may be cut down to the next edge.
    let top: CGFloat
    let foot: CGFloat
    /// What can be seen of the list, or `nil` for a sheet that is not on it.
    let sight: CGFloat?
    /// How high the first of them are, which need not wait for the rest.
    var first = CGFloat.infinity

    func body(content: Content) -> some View {
        content.visualEffect { [top, foot, sight, first] layer, proxy in
            guard let sight else { return layer.opacity(1) }
            let edge = proxy.frame(in: .scrollView(axis: .vertical)).minY
            let end = max(top, proxy.size.height - PlacesPlan.lap - foot)
            return layer.opacity(
                PlacesColumn.opacity(of: edge + top...edge + end, first: first, top: top, sight: sight))
        }
    }
}

/// The round corners of a sheet on the list. Over the open strip its lower end is cut away along the edge of that one.
struct ColumnEdge: ViewModifier {
    let isCut: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.mask {
            ZStack {
                CutSheet()
                UnevenRoundedRectangle(
                    topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
                    .opacity(isCut ? 0 : 1)
            }
            .animation(reduceMotion ? nil : .coverFades, value: isCut)
        }
    }
}

/// A sheet over the open strip: it goes down beside that one's round corner, and ends in a corner of its own at the
/// other side, where the sky flows out into the page.
struct CutSheet: Shape {
    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }

    func path(in rect: CGRect) -> Path {
        let (width, corner) = (rect.width, Stage.corner)
        let height = rect.height - PlacesPlan.lap
        let inner = max(0, min(20, height - corner))
        var path = Path()
        path.move(to: CGPoint(x: 0, y: corner))
        path.addArc(
            tangent1End: .zero, tangent2End: CGPoint(x: corner, y: 0), radius: corner)
        path.addLine(to: CGPoint(x: width - corner, y: 0))
        path.addArc(
            tangent1End: CGPoint(x: width, y: 0), tangent2End: CGPoint(x: width, y: corner), radius: corner)
        path.addLine(to: CGPoint(x: width, y: height - inner))
        path.addArc(
            tangent1End: CGPoint(x: width, y: height), tangent2End: CGPoint(x: width - inner, y: height),
            radius: inner)
        path.addLine(to: CGPoint(x: corner, y: height))
        path.addArc(
            tangent1End: CGPoint(x: 0, y: height), tangent2End: CGPoint(x: 0, y: height + corner), radius: corner)
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// The light on the edge of the open strip, which runs out where its sky becomes that of the page.
struct OpenRim: View {
    let palette: Palette

    var body: some View {
        let colors = palette.outline.map { [(Color($0), 0.0), (Color($0), 1.0)] } ?? [
            (.white.opacity(palette.isDark ? 0.3 : 0.75), 0), (.white.opacity(palette.isDark ? 0.26 : 0.6), 0.35),
            (.white.opacity(0), 1),
        ]
        OpenEdge()
            .stroke(
                LinearGradient(
                    stops: colors.map { Gradient.Stop(color: $0.0, location: $0.1) }, startPoint: .leading,
                    endPoint: .trailing),
                lineWidth: palette.outline == nil ? 1 : 1.5)
    }
}

private struct OpenEdge: Shape {
    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }

    func path(in rect: CGRect) -> Path {
        let line: CGFloat = 0.5
        var path = Path()
        path.move(to: CGPoint(x: line, y: Stage.corner))
        path.addArc(
            tangent1End: CGPoint(x: line, y: line), tangent2End: CGPoint(x: Stage.corner, y: line),
            radius: Stage.corner - line)
        path.addLine(to: CGPoint(x: rect.width - 20, y: line))
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Shows where the arrow keys are in the list.
struct KeyMark: View {
    let color: Color

    var body: some View {
        // Half as high as the lowest strip.
        RoundedRectangle(cornerRadius: 27, style: .circular)
            .strokeBorder(color, lineWidth: 2)
            .padding(5)
            .padding(.bottom, PlacesPlan.lap)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct FreeScroll: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {}
}

/// The narrow list comes to rest with an edge at its top, and runs out there once it is scrolled.
struct ColumnScroll: ViewModifier {
    let isColumn: Bool
    /// The end of a strip that is higher than what can be seen would never come to rest there.
    let hasHighStrip: Bool

    @State private var isMoved = false

    func body(content: Content) -> some View {
        if isColumn {
            content
                .scrollTargetBehavior(
                    hasHighStrip ? AnyScrollTargetBehavior(FreeScroll()) : AnyScrollTargetBehavior(.viewAligned))
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 4 } action: { isMoved = $1 }
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: isMoved ? 14 : 0)
                        Color.black
                    }
                }
        } else {
            content
        }
    }
}
