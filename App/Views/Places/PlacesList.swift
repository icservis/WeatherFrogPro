import SwiftUI
import WeatherFrogKit

/// The strips under their title, one sheet overlapping the next, and the frog on the edge of the open one.
struct PlacesList: View {
    let plan: PlacesPlan
    let look: PhoneLook
    let size: CGSize
    let safeTop: CGFloat
    /// What the low sheet covers.
    let foot: CGFloat
    /// What the capsule over that covers of it, which brings back a place.
    var undo: CGFloat = 0
    /// From the safe area down to the first edge.
    @Binding var headHeight: CGFloat
    let credit: CreditModel.Credit
    let sounds: FrogSounds
    let window: WindowState
    let desk: PlaceDesk
    var hasSettings = true
    var close: (() -> Void)?
    /// Set in a wide window, where the list is a narrow column under a head of its own. The page's sky shows through
    /// its open strip, and the frog sits on the page.
    var column: PlacesColumn?
    /// The strip that the arrow keys have reached.
    var marked: Place.ID?
    @Binding var isEditing: Bool
    let open: (Place.ID) -> Void
    let act: (PlaceAction, Place) -> Void
    let move: (Place.ID, (from: Int, to: Int)) -> Void
    /// How high all strips are, with the headings between them.
    var measure: (CGFloat) -> Void = { _ in }

    @State private var position = ScrollPosition(edge: .top)
    /// Nobody has scrolled or changed the list yet.
    @State private var isFresh = true
    /// In a wide window: one is higher than what can be seen of the list.
    @State private var hasHighStrip = false
    @State private var autoScroll: Task<Void, Never>?
    @Environment(\.weatherFormat) private var format
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if column == nil {
                    PlacesHead(
                        plan: plan, palette: look.palette, window: window, hasSettings: hasSettings, close: close,
                        isEditing: $isEditing)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headHeight = $0 }
                        .padding(.top, max(safeTop, 14))
                }
                sheets
            }
            .frame(width: size.width)
            .frame(minHeight: column == nil ? size.height : nil, alignment: .top)
            .coordinateSpace(.named(ListSpace()))
            .background {
                Color.clear.contentShape(.rect).onTapGesture(perform: tapBeside)
                    .accessibilityElement()
                    .accessibilityLabel(Text("Close", comment: "Spoken for the cross that closes a page."))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, tapBeside)
                    .accessibilityHidden(true, isEnabled: !isUnderSearch)
            }
        }
        .contentMargins(.bottom, column == nil ? 0 : undo, for: .scrollContent)
        .scrollPosition($position)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .plainScrollEdge()
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { _, offset in
            desk.scrolled = offset
            reportOpenStrip()
            desk.follow(animation: slide)
        }
        .onScrollPhaseChange { _, phase in
            if phase != .idle { isFresh = false }
            if phase == .interacting { desk.closePush(animation: slide) }
        }
        .onChange(of: foot) { showOpenStrip() }
        .onChange(of: isEditing) {
            isFresh = false
            // It could not be put back while the list is changed.
            desk.closePush(animation: slide)
        }
        .onChange(of: window.isFinding) { desk.closePush(animation: slide) }
        .onChange(of: column?.sight) {
            measureStrips()
            showOpenStrip()
        }
        .onChange(of: openID) { if column != nil, let openID { bringIntoSight(openID) } }
        .onChange(of: marked) {
            guard let marked else { return }
            isFresh = false
            bringIntoSight(marked)
        }
        .overlay(alignment: .top) { if column == nil { veil } }
        .modifier(ColumnScroll(isColumn: column != nil, hasHighStrip: hasHighStrip))
    }

    /// The list goes away under the clock, not through it.
    private var veil: some View {
        let paper = Color(look.palette.paper)
        return LinearGradient(
            stops: [.init(color: paper, location: 0.66), .init(color: paper.opacity(0), location: 1)],
            startPoint: .top, endPoint: .bottom)
            .frame(height: safeTop + 12)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The sheet of the search lies over the strips of a phone. None of them opens its place then.
    private var isUnderSearch: Bool { column == nil && window.isFinding }

    private var slide: Animation? { reduceMotion ? nil : .timingCurve(0.25, 0.85, 0.3, 1, duration: 0.28) }

    private var sheets: some View {
        VStack(spacing: -PlacesPlan.lap) {
            ForEach(Array(plan.items.enumerated()), id: \.element.id) { index, item in
                sheet(item)
                    .zIndex(isDragged(item) ? 1000 : Double(index))
                    .transition(.opacity)
                    // They overlap, which would mix them up.
                    .accessibilitySortPriority(Double(plan.items.count - index))
            }
            if column == nil, !plan.items.isEmpty { end.zIndex(999) }
        }
        .scrollTargetLayout(isEnabled: column != nil)
        .onGeometryChange(for: CGFloat.self) { $0.size.height - PlacesPlan.lap } action: { measure(max(0, $0)) }
        .accessibilityElement(children: .contain)
        .accessibilityHidden(true, isEnabled: isUnderSearch)
        .overlayPreferenceValue(OpenStrip.self) { strip in
            GeometryReader { space in
                if column == nil, let strip {
                    let frame = space[strip]
                    let height = SheetMotion.frogWidth * Stage.frogPicture.height / Stage.frogPicture.width
                    LivingFrog(
                        mood: look.mood, isResting: window.isFinding || window.isShowingRoad,
                        size: CGSize(width: SheetMotion.frogWidth, height: height), sounds: sounds)
                        .pageFrog(window)
                        .offset(
                            x: frame.maxX - SheetMotion.frogWidth - 12,
                            y: frame.minY - height * Stage.frogChin / Stage.frogPicture.height)
                }
            }
        }
    }

    private func isDragged(_ item: PlacesPlan.Item) -> Bool {
        if case .strip(let strip) = item { strip.id == desk.draggedID } else { false }
    }

    @ViewBuilder private func sheet(_ item: PlacesPlan.Item) -> some View {
        switch item {
        case .heading(let heading, let isUnderFrog):
            if let column {
                ColumnBand(
                    heading: heading, column: column, palette: look.palette, isCut: isUnderFrog && isOpenClear)
            } else {
                Text(heading.name)
                    .modifier(PlacesHeading(palette: look.palette))
                    .frame(minHeight: 22)
                    .padding(.top, 15)
                    .padding(
                        .bottom, plan.headingHeight - 37 + PlacesPlan.lap + (isUnderFrog ? PlacesPlan.frogRoom : 0))
                    .padding(.horizontal, Stage.margin)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { PaperSheet(palette: look.palette) }
                    .onTapGesture(perform: tapBeside)
            }
        case .strip(let strip):
            PlaceSlot(
                strip: strip, height: stripHeight, palette: look.palette, isEditing: isEditing && !strip.isHere,
                isFrogAway: window.isFrogOnSheet, desk: desk, slide: slide, stand: stand(of: strip),
                edit: editFromMenu, tap: { tap(strip.id) },
                act: { act($0, strip.place) }, steps: steps(of: strip)
            ) { step(strip.id, by: $0) } drag: { moved in
                drag(strip.id, moved)
            }
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(ListSpace()))
            } action: { frame in
                desk.frames[strip.id] = frame
                measureStrips()
                if strip.isOpen {
                    showOpenStrip()
                    reportOpenStrip()
                }
            }
        }
    }

    private var stripHeight: CGFloat { column?.stripHeight ?? plan.stripHeight }

    // MARK: In a wide window

    /// The sky of the page shows through the open strip while nothing moves there. A strip that was just chosen keeps
    /// its own until the page has it, too.
    private var isOpenClear: Bool {
        column != nil && window.hasSky(of: openID)
            && desk.draggedID == nil && (desk.pushedID == nil || desk.pushedID != openID)
    }

    private var openID: Place.ID? { plan.strips.first(where: \.isOpen)?.id }

    private func stand(of strip: PlaceStripPlan) -> ColumnStand? {
        column.map {
            ColumnStand(
                column: $0, page: look.palette, isClear: strip.isOpen && isOpenClear,
                isCut: strip.isUnderFrog && isOpenClear, isMarked: strip.id == marked)
        }
    }

    /// A mouse moves the strips as they are.
    private static var needsEdit: Bool {
        #if os(macOS)
        false
        #else
        true
        #endif
    }

    /// The narrow list has no button for it over the strips.
    private var editFromMenu: (() -> Void)? {
        guard column != nil, Self.needsEdit, plan.canEdit else { return nil }
        return { withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { isEditing = true } }
    }

    /// From where the list is now, and no further than it takes.
    private func bringIntoSight(_ id: Place.ID) {
        guard let column, let frame = desk.frames[id] else { return }
        let offset = column.offset(
            toShow: frame.minY...max(frame.minY, frame.maxY - PlacesPlan.lap), tops: desk.frames.values.map(\.minY),
            scrolled: desk.scrolled)
        if abs(offset - desk.scrolled) > 1 { withAnimation(slide) { position.scrollTo(y: offset) } }
    }

    /// The last sheet, with the mark of the weather once for all places.
    private var end: some View {
        Group {
            if plan.hasWeather {
                WeatherCreditView(credit: credit, palette: look.palette)
            } else {
                Color.clear.frame(height: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Stage.margin)
        .padding(.top, 14)
        .padding(.bottom, foot + undo + 20)
        // Longer than the page, so that its end stays out of sight when that is pulled.
        .background { PaperSheet(palette: look.palette).padding(.bottom, -600) }
        .onTapGesture(perform: tapBeside)
    }

    // MARK: What a finger does

    private func tap(_ id: Place.ID) {
        if desk.pushedID != nil {
            desk.closePush(animation: slide)
        } else if window.isFinding {
            window.isFinding = false
        } else {
            open(id)
        }
    }

    private func tapBeside() {
        desk.closePush(animation: slide)
        window.isFinding = false
    }

    private func measureStrips() {
        guard let column else { return }
        let isHigh = desk.frames.values.contains { $0.height - PlacesPlan.lap > column.sight }
        if isHigh != hasHighStrip { hasHighStrip = isHigh }
    }

    /// Measured, because strips are as high as their words. Again when they grow with the weather that comes.
    private func showOpenStrip() {
        guard isFresh, !window.isFinding, let strip = plan.strips.first(where: \.isOpen),
            let frame = desk.frames[strip.id] else { return }
        let height = frame.height - PlacesPlan.lap
        let offset = column?.offset(
            toShow: frame.minY...frame.minY + max(0, height), tops: desk.frames.values.map(\.minY)
        ) ?? (size.height < 480 ? 0 : PlacesPlan.firstOffset(of: (frame.minY, height), page: size.height, foot: foot))
        if abs(offset - desk.scrolled) > 1 { position.scrollTo(y: offset) }
    }

    private func reportOpenStrip() {
        // Not once another place was opened, whose strip is on its way. From a wide window no page flies out.
        guard column == nil, window.page == .places || window.isFinding,
            let strip = plan.strips.first(where: \.isOpen) else { return }
        window.strip = desk.frameInWindow(strip.id).map {
            ($0, strip.sky(format), SmallSky.aside(of: strip.id))
        }
    }

    private func steps(of strip: PlaceStripPlan) -> Set<Int> {
        let pinned = plan.strips.filter(\.isPinned)
        guard strip.isPinned, pinned.count > 1 else { return [] }
        return pinned.first?.id == strip.id ? [1] : pinned.last?.id == strip.id ? [-1] : [-1, 1]
    }

    private func step(_ id: Place.ID, by step: Int) {
        guard let from = plan.strips.filter(\.isPinned).firstIndex(where: { $0.id == id }) else { return }
        // The destination counts the places before the move.
        withAnimation(slide) { move(id, (from, step > 0 ? from + 2 : from - 1)) }
    }

    private func drag(_ id: Place.ID, _ moved: CGFloat?) {
        guard let moved else {
            autoScroll?.cancel()
            autoScroll = nil
            // The plan has the new order already, the book has it not.
            let change = desk.order.flatMap { order in desk.pinnedAtStart.flatMap { order.change(of: id, in: $0) } }
            desk.endDrag(animation: slide) { if let change { move(id, change) } }
            return
        }
        desk.drag(
            id, by: moved, in: plan, frogRoom: column == nil ? PlacesPlan.frogRoom : 0, animation: slide)
        scrollAlong()
    }

    /// Near the upper or the lower end the list goes on under the finger.
    private func scrollAlong() {
        guard speedAtFinger != 0 else {
            autoScroll?.cancel()
            autoScroll = nil
            return
        }
        guard autoScroll == nil else { return }
        autoScroll = Task {
            while !Task.isCancelled, speedAtFinger != 0 {
                let rest = column == nil ? foot + 60 : 0
                let end = max(0, (desk.frames.values.map(\.maxY).max() ?? 0) + rest - size.height)
                let next = min(end, max(0, desk.scrolled + speedAtFinger))
                if next == desk.scrolled { break }
                position.scrollTo(y: next)
                try? await Task.sleep(for: .milliseconds(16))
            }
            autoScroll = nil
        }
    }

    private var speedAtFinger: CGFloat {
        guard let top = desk.draggedTopInWindow else { return 0 }
        if top < safeTop + 24 { return -7 }
        return top + stripHeight > size.height - foot - 8 ? 7 : 0
    }
}

struct ListSpace: Hashable {}

/// The edge that the frog holds.
struct OpenStrip: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The title of the page, the heading over the first strip and the buttons.
private struct PlacesHead: View {
    let plan: PlacesPlan
    let palette: Palette
    let window: WindowState
    let hasSettings: Bool
    let close: (() -> Void)?
    @Binding var isEditing: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Places")
                .font(.largeTitle.bold())
                .tracking(-0.85)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
                .padding(.trailing, (plan.canEdit ? 146 : 52) + (close == nil ? 0 : 52))
                .padding(.top, 5)
                // Up to his eyes, which large words would reach.
                .padding(.bottom, plan.topHeading == nil && plan.isFrogFirst ? 42 : 0)
            if let heading = plan.topHeading {
                let words = Text(heading.name).modifier(PlacesHeading(palette: palette))
                ViewThatFits(in: .horizontal) {
                    // Beside the frog, or over him.
                    words.fixedSize().padding(.trailing, plan.isFrogFirst ? PlacesPlan.frogSide : 0)
                    words.padding(.bottom, plan.isFrogFirst ? PlacesPlan.frogRoom : 0)
                }
                .padding(.top, plan.top - 82.5)
                .padding(.bottom, 16)
            }
        }
        .padding(.leading, Stage.margin)
        .padding(.trailing, 16)
        .frame(maxWidth: .infinity, minHeight: plan.top, alignment: .topLeading)
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                if plan.canEdit { edit }
                if hasSettings {
                    RoundButton(title: Text("Settings"), symbol: "gearshape.fill", symbolSize: 16, palette: palette) {
                        // The places stay under the settings, also after a search from another page.
                        if window.isFinding { (window.page, window.isFinding) = (.places, false) }
                        window.isShowingSettings = true
                    }
                }
                if let close {
                    RoundButton(
                        title: PlacesToggleTitle(isShown: true).title, symbol: "list.bullet", symbolSize: 17,
                        palette: palette, action: close)
                }
            }
            .padding(.trailing, 16)
        }
    }

    private var edit: some View {
        Button(action: toggleEditing) {
            label
                .font(.system(size: 17, weight: .medium))
                .tracking(-0.25)
                .padding(.horizontal, 16)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .modifier(SkyGlass(palette: palette, shape: .capsule))
        #if os(iOS)
        .largeSign(label, action: toggleEditing)
        #endif
    }

    private func toggleEditing() {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { isEditing.toggle() }
    }

    private var label: Text {
        isEditing
            ? Text("Done")
            : Text("Edit", comment: "Button over the list of places that shows the ways to change it.")
    }
}

private struct PlacesHeading: ViewModifier {
    let palette: Palette

    func body(content: Content) -> some View {
        content
            .font(.headline)
            .tracking(-0.34)
            .foregroundStyle(Color(palette.ink2))
            .accessibilityAddTraits(.isHeader)
    }
}
