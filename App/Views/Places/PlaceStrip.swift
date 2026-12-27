import SwiftUI
import WeatherFrogKit

/// A place under its own sky.
struct PlaceStrip: View {
    let strip: PlaceStripPlan
    let height: CGFloat
    let isEditing: Bool
    let isFrogAway: Bool
    let tap: () -> Void
    let act: (PlaceAction) -> Void
    let steps: Set<Int>
    let step: (Int) -> Void
    let drag: (CGFloat?) -> Void
    /// No sheet lies over its lower end.
    var isLifted = false
    /// Set in a wide window, where the list is a narrow column.
    var stand: ColumnStand?
    /// Begins to change the list, where no button over it does.
    var edit: (() -> Void)?

    @State private var isHovered = false
    @State private var words = CGRect.zero
    @State private var number = CGRect.zero
    @State private var width: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.weatherFormat) private var format
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let scenery = strip.scenery
        let own = Palette(
            scenery?.backdrop ?? .cloud, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let palette = strip.isOpen ? stand?.page ?? own : own
        let ink = scenery == nil && stand?.isClear != true ? palette.ink : palette.words
        // Not a `Group`, which would fade the sky with the words. The old words go at once, or both could be read.
        ZStack(alignment: .topLeading) {
            if isEditing {
                editing(ink, palette)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            } else {
                Button(action: tap) {
                    resting(ink, palette)
                        .contentShape(.rect(topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner))
                }
                .buttonStyle(DimmingButtonStyle())
                // On the words only: on the whole strip every tap would raise it over the next one.
                .contextMenu { menu } preview: { lifted(palette) }
                .modifier(SpokenStrip(strip: strip, act: act, steps: steps, step: step))
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
        .foregroundStyle(Color(ink))
        .coordinateSpace(.named(StripSpace()))
        .background { ground(scenery, palette) }
        .modifier(StripEdge(isCut: stand?.isCut, isLifted: isLifted))
        .overlay { if stand?.isMarked == true { KeyMark(color: Color(ink)) } }
        .onHover { isHovered = $0 && stand != nil }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    // MARK: Words

    private func resting(_ ink: LinearColor, _ palette: Palette) -> some View {
        // The number under the words where those are very large.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            text(ink, palette)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let row = strip.row {
                PlaceFigure(
                    text: format.temperature(row.temperature), palette: palette,
                    height: stand == nil ? PlacesPlan.figureHeight : PlacesColumn.figureHeight)
                    .padding(
                        .top,
                        stand.map { $0.column.figureTop - $0.column.wordsTop } ?? (typeSize.isAccessibilitySize
                            ? 0 : height - 2 * PlacesPlan.figureFoot - PlacesPlan.figureHeight)
                    )
                    .padding(.bottom, stand == nil ? PlacesPlan.figureFoot : 0)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(StripSpace())) } action: { number = $0 }
            }
        }
        .padding(.horizontal, Stage.margin)
        .padding(.leading, stand?.column.lead ?? 0)
        .modifier(stripHeight)
        .modifier(WholeStripWords(stand: stand))
    }

    private var stripHeight: StripHeight {
        StripHeight(
            height: height, isUnderFrog: strip.isUnderFrog && stand == nil, top: stand?.column.wordsTop ?? 19)
    }

    private func text(_ ink: LinearColor, _ palette: Palette) -> some View {
        let soft = Color(strip.row == nil && stand?.isClear != true ? palette.ink2 : ink)
        return Group {
            if stand != nil {
                ColumnWords(strip: strip, soft: soft)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        if strip.isHere {
                            Image(systemName: "location.fill").font(.system(size: 18)).drawnInItsColour()
                        }
                        Text(verbatim: strip.name).font(.title2.weight(.semibold)).tracking(-0.44)
                    }
                    // A line of 22 in the drawing.
                    if let area = strip.area {
                        Text(verbatim: area).font(.body.weight(.medium)).padding(.bottom, 1.4)
                    }
                    Text(verbatim: strip.line)
                        .font(.body.weight(.medium))
                        .foregroundStyle(soft)
                }
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(StripSpace())) } action: { words = $0 }
        .padding(.top, stand == nil ? 0.5 : 0)
        .padding(.bottom, stand.map { max(0, height - $0.column.wordsFoot) } ?? height - 68)
    }

    // MARK: While the list is changed

    private func editing(_ ink: LinearColor, _ palette: Palette) -> some View {
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return HStack(alignment: .top, spacing: 10) {
            tool(.remove) {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(palette.ink))
                    .frame(width: 28, height: 28)
                    .background(minusGround(palette), in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.5) }
            }
            layout {
                text(ink, palette)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .modifier(SpokenStrip(strip: strip, act: act, steps: steps, step: step))
                HStack(spacing: 0) {
                    // A narrow column has no room for them beside a name. They are in its menu.
                    ForEach(stand == nil ? strip.actions.filter { $0 != .remove } : [], id: \.self) { action in
                        tool(action) { Image(systemName: action.symbol).font(.system(size: 18)) }
                    }
                    if strip.isPinned { handle }
                }
            }
        }
        .padding(.leading, 10 + (stand?.column.lead ?? 0))
        .padding(.trailing, 8)
        .modifier(stripHeight)
        .modifier(WholeStripWords(stand: stand))
        .contentShape(.rect)
    }

    private func minusGround(_ palette: Palette) -> Color {
        palette.isDark ? Color(LinearColor(hex: 0x465260)).opacity(0.7) : .white.opacity(0.5)
    }

    private func tool(_ action: PlaceAction, @ViewBuilder symbol: () -> some View) -> some View {
        Button { act(action) } label: {
            symbol().frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(FadingButtonStyle())
        .accessibilityLabel(Text(verbatim: "\(String(localized: action.name)): \(strip.name)"))
        #if os(macOS)
        .help(Text(action.name))
        #endif
    }

    private var handle: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 19, weight: .medium))
            .frame(width: 44, height: 44)
            .drawnInItsColour()
            .contentShape(.rect)
            .pans(TouchPan { drag($0.height) } ended: { _ in drag(nil) })
            // Moving up and down is among the actions of the place.
            .accessibilityHidden(true)
    }

    @ViewBuilder private var menu: some View {
        ForEach(strip.actions, id: \.self) { action in
            Button(role: action == .remove ? .destructive : nil) { act(action) } label: {
                Label { Text(action.name) } icon: { Image(systemName: action.symbol) }
            }
        }
        if let edit, strip.isPinned {
            Divider()
            Button("Edit", systemImage: "line.3.horizontal", action: edit)
        }
    }

    /// The strip with its sky, as it is held up over the list by a long press.
    private func lifted(_ palette: Palette) -> some View {
        PlaceStrip(
            strip: strip, height: height, isEditing: false, isFrogAway: true,
            tap: {}, act: { _ in }, steps: [], step: { _ in }, drag: { _ in },
            stand: stand.map { ColumnStand(column: $0.column, page: $0.page, isOnList: false) }
        )
        .frame(width: width)
        // The corners cut out of it are rounder than those of the preview.
        .background {
            if strip.scenery == nil { Color(palette.paper) } else { SkyView(fields: palette.sky, ratio: 1) }
        }
        .environment(\.weatherFormat, format)
    }

    // MARK: Sky

    private func ground(_ scenery: Scenery?, _ palette: Palette) -> some View {
        let isClear = stand?.isClear == true
        return ZStack {
            if isClear {
                OpenRim(palette: palette).transition(.opacity)
            } else {
                sky(scenery, palette).transition(.opacity)
            }
            if isHovered {
                // Half as much light again.
                if isClear {
                    OpenRim(palette: palette).opacity(0.5)
                } else {
                    RimLight(
                        shape: UnevenRoundedRectangle(
                            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular),
                        isDark: palette.isDark)
                        .opacity(0.5)
                }
            }
        }
        .animation(reduceMotion ? nil : .coverFades, value: isClear)
        .accessibilityHidden(true)
    }

    /// Drawn once and then only moved, because a page of skies would be too much for every frame of scrolling.
    private func sky(_ scenery: Scenery?, _ palette: Palette) -> some View {
        GeometryReader { space in
            let shape = UnevenRoundedRectangle(
                topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
            ZStack(alignment: .topTrailing) {
                if let scenery {
                    let quiet = [words, isEditing ? .zero : number].filter { !$0.isEmpty }
                    SkyView(
                        fields: palette.sky,
                        ratio: space.size.height / max(1, space.size.height - PlaceFlight.stripFoot))
                    if scenery.falling != .none {
                        StandingFall(falling: scenery.falling, seed: seed, quiet: quiet)
                    } else if scenery.backdrop == .night {
                        StandingStars(seed: seed, quiet: quiet)
                    }
                    RimLight(shape: shape, isDark: palette.isDark)
                    if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
                } else {
                    PaperSheet(palette: palette, isLit: true)
                }
                if strip.isOpen, stand == nil {
                    EdgeFrogShadow(isAwake: true, size: Self.frog, palette: palette)
                        // To the right of him in every language.
                        .offset(
                            x: layoutDirection == .rightToLeft ? -21 : -3,
                            y: 10 - Self.frog.height * Stage.frogChin / Stage.frogPicture.height
                        )
                        .opacity(isFrogAway ? 0 : 1)
                }
            }
            .drawingGroup()
        }
    }

    private static let frog = CGSize(
        width: SheetMotion.frogWidth,
        height: SheetMotion.frogWidth * Stage.frogPicture.height / Stage.frogPicture.width)

    /// The same at every start.
    private var seed: Int {
        strip.name.unicodeScalars.reduce(90) { ($0 * 31 + Int($1.value)) % 9973 } + 1
    }
}

extension View {
    /// On the Mac a symbol that stands alone was white in the dark, whatever its colour. Drawn like this it is not.
    @ViewBuilder func drawnInItsColour() -> some View {
        #if os(macOS)
        drawingGroup()
        #else
        self
        #endif
    }
}

private struct StripSpace: Hashable {}

/// Room over the words, and for what lies under the next sheet.
private struct StripHeight: ViewModifier {
    let height: CGFloat
    let isUnderFrog: Bool
    let top: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.top, top)
            .frame(minHeight: height, alignment: .top)
            .padding(.bottom, PlacesPlan.lap + (isUnderFrog ? PlacesPlan.frogRoom : 0))
    }
}

/// - Parameter isCut: `nil` for a phone's page.
private struct StripEdge: ViewModifier {
    let isCut: Bool?
    let isLifted: Bool

    func body(content: Content) -> some View {
        if let isCut {
            content.modifier(ColumnEdge(isCut: isCut))
        } else {
            let foot = isLifted ? Stage.corner : 0
            content.clipShape(
                .rect(
                    topLeadingRadius: Stage.corner, bottomLeadingRadius: foot, bottomTrailingRadius: foot,
                    topTrailingRadius: Stage.corner, style: .circular))
        }
    }
}

private struct WholeStripWords: ViewModifier {
    let stand: ColumnStand?

    func body(content: Content) -> some View {
        if let stand {
            content.modifier(WholeWords(
                top: stand.column.wordsTop, foot: stand.column.stripHeight - stand.column.wordsFoot - 7,
                sight: stand.isOnList ? stand.column.sight : nil))
        } else {
            content
        }
    }
}

/// One element for a place: opening it, with all that can be done among its actions.
private struct SpokenStrip: ViewModifier {
    let strip: PlaceStripPlan
    let act: (PlaceAction) -> Void
    let steps: Set<Int>
    let step: (Int) -> Void

    @Environment(\.weatherFormat) private var format

    func body(content: Content) -> some View {
        content
            .accessibilityLabel(Text(verbatim: words))
            .accessibilityAddTraits(strip.isOpen ? .isSelected : [])
            .accessibilityActions {
                ForEach(strip.actions, id: \.self) { action in
                    Button { act(action) } label: { Text(action.name) }
                }
                if steps.contains(-1) {
                    Button { step(-1) } label: {
                        Text("Move up", comment: "VoiceOver action: moves a pinned place one up in the list.")
                    }
                }
                if steps.contains(1) {
                    Button { step(1) } label: {
                        Text("Move down", comment: "VoiceOver action: moves a pinned place one down in the list.")
                    }
                }
            }
    }

    private var words: String {
        [strip.name, strip.area, strip.line, strip.row.map { format.spokenTemperature($0.temperature) }]
            .compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

private struct DimmingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { Color.black.opacity(configuration.isPressed ? 0.07 : 0) }
    }
}

/// The number of a strip.
private struct PlaceFigure: View {
    let text: String
    let palette: Palette
    let height: CGFloat

    var body: some View {
        let figure = TemperatureFigure(text, height: height)
        ZStack(alignment: .topLeading) {
            paint(figure.outline)
            paint(figure.ring)
        }
        .frame(width: figure.width, height: figure.height, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        // Its shadow reaches further than its frame.
        .padding(12)
        .drawingGroup()
        .padding(-12)
        .accessibilityHidden(true)
    }

    private func paint(_ path: Path) -> some View {
        FigurePaint(path: path, scale: height / Stage.figureHeight, palette: palette)
    }
}

/// A clear night in a small sky.
private struct StandingStars: View {
    let seed: Int
    let quiet: [CGRect]

    var body: some View {
        Canvas { context, size in
            var dice = Dice(seed)
            for _ in 0..<23 {
                let place = CGPoint(x: dice.next() * size.width, y: pow(dice.next(), 1.3) * size.height * 0.72)
                let radius = 0.45 + dice.next() * 0.7
                let light = 0.35 + dice.next() * 0.6
                guard !quiet.contains(where: { $0.insetBy(dx: -4, dy: -4).contains(place) }) else { continue }
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius)),
                    with: .color(.white.opacity(light)))
            }
        }
        .accessibilityHidden(true)
    }
}
