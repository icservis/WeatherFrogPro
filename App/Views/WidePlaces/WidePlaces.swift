import SwiftUI
import WeatherFrogKit

/// The places of a wide window. The largest texts need all of its width, and have the page of a phone.
struct WidePlaces: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    let isSearchingHere: Bool
    let stage: WideStage
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let sky = window.pageSky ?? .weather(.cloud)
        let look = PhoneLook(
            palette: sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased),
            mood: mood(under: sky))
        let openID = isSearchingHere ? Place.hereID : weather.place?.id
        if stage.hasLargeText {
            PlacesPage(
                services: services, window: window, openID: openID, look: look, hasSettings: !stage.isMac,
                close: window.closePlaces, selection: $selection, choose: choose)
        } else {
            WidePlacesColumn(
                services: services, window: window, openID: openID, stage: stage, look: look,
                glassInk: look.palette.inkOnSky(isClear: !reduceTransparency && contrast != .increased),
                selection: $selection, choose: choose)
        }
    }

    /// Without weather he sleeps. While it is on its way he looks out for it.
    private func mood(under sky: PageSky) -> FrogMood {
        if !isSearchingHere, case .failed = weather.state { return .asleep }
        return if case .weather(let backdrop) = sky { FrogMood(backdrop) } else { .awake }
    }
}

/// The list beside the page, or in the place of a part of it. It has no ground of its own: the page's sky goes on
/// behind it, and shows through the strip of the open place.
private struct WidePlacesColumn: View {
    let services: AppServices
    let window: WindowState
    let openID: Place.ID?
    let stage: WideStage
    let look: PhoneLook
    let glassInk: LinearColor
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    /// Not the window's: another list may begin to watch before this one ends.
    @State private var id = UUID()
    @State private var isOnScreen = false
    @State private var ownEditing = false
    @State private var ownRenaming: Place?
    @State private var desk = PlaceDesk()
    /// The strip that the arrow keys have reached.
    @State private var marked: Place.ID?
    @State private var stripsHeight: CGFloat?
    @State private var lowHeight: CGFloat?
    @State private var undoHeight = FootStand.height

    @State private var search: TownSearch
    @State private var answer: TownAnswer?
    /// The town that Return opens.
    @State private var markedHit: Place.ID?
    @State private var townReturn = TownReturn()
    /// The list came only for the search, and goes with it.
    @State private var isHereToFind = false
    /// The one that the field was opened for, see `WindowState.searches`.
    @State private var knownSearch = 0
    /// "Use my location" was pressed here, so its weather opens once it is found.
    @State private var isAskingHere = false
    @FocusState private var focus: ColumnFocus?
    /// The list had the keys when the road came over it.
    @State private var hadFocus = false

    @ScaledMetric(relativeTo: .subheadline) private var scale = 1
    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        services: AppServices, window: WindowState, openID: Place.ID?, stage: WideStage, look: PhoneLook,
        glassInk: LinearColor, selection: Binding<Place.ID?>, choose: @escaping (Place) -> Void
    ) {
        self.services = services
        self.window = window
        self.openID = openID
        self.stage = stage
        self.look = look
        self.glassInk = glassInk
        _selection = selection
        self.choose = choose
        _search = State(initialValue: TownSearch(towns: services.towns))
    }

    var body: some View {
        let plan = plan
        let column = column(plan)
        ZStack(alignment: .topLeading) {
            if window.isFinding {
                ColumnAnswers(
                    answer: answer, marked: markedHit, pinned: Set(services.places.book.pinned.map(\.id)),
                    column: column, palette: look.palette, ways: ways(way, isFoot: false),
                    choose: choose, pin: { services.places.pin($0) })
                    .offset(y: column.answersTop)
                    .transition(.opacity)
                    .accessibilitySortPriority(2)
            } else {
                strips(plan, column).transition(.opacity).accessibilitySortPriority(2)
                ColumnFoot(
                    services: services, column: column, palette: look.palette,
                    ways: ways(footWay, isFoot: true),
                    renaming: Binding { renaming } set: { renaming = $0 }, typed: stage.isLow ? window.newName : nil,
                    isCovered: window.isShowingSettings || window.isShowingRoad,
                    remember: { if stage.isLow { window.newName = $0 } },
                    measure: { lowHeight = $0 })
                    .offset(y: column.floor)
                    .transition(.opacity)
                    .accessibilitySortPriority(1)
                UndoCapsule(
                    places: services.places, window: window, palette: look.palette, height: $undoHeight)
                    // Not on the frame, which would hide the low sheet from VoiceOver's finger.
                    .accessibilitySortPriority(1.5)
                    .padding(.leading, column.lead)
                    .padding(.horizontal, 14)
                    .padding(.bottom, column.undo(undoHeight).foot)
                    .frame(width: column.size.width, height: column.size.height, alignment: .bottom)
            }
            ColumnHead(
                window: window, column: column, palette: look.palette, ink: glassInk,
                heading: plan.topHeading, isActive: window.isFinding, text: $search.text,
                isEditing: editing, focus: $focus, open: { window.isFinding = true }, close: stopFinding,
                submit: pressReturn, step: stepThroughHits)
                .accessibilitySortPriority(3)
                .opacity(column.hasFormAlone ? 0 : 1)
                .allowsHitTesting(!column.hasFormAlone)
                .accessibilityHidden(column.hasFormAlone)
        }
        .animation(.easeOut(duration: 0.2), value: window.isFinding)
        .animation(reduceMotion ? nil : .placesSlide, value: renaming)
        .frame(width: column.size.width, height: column.size.height, alignment: .topLeading)
        .background { escape }
        .backgroundPreferenceValue(OpenStrip.self) { open in
            GeometryReader { space in
                let words = column.words(
                    open: isOpenClear ? open.map { space[$0] } : nil,
                    hasTitle: plan.topHeading != nil && !window.isFinding)
                // Once the list stands still.
                Color.clear.task(id: words) {
                    guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
                    window.setListWords(id, words)
                }
            }
        }
        .foregroundStyle(Color(look.palette.ink))
        .tint(Color(look.palette.blue))
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, leave)
        .onAppear {
            isOnScreen = true
            // A phone on its side knows by itself what was open before the search.
            isHereToFind = window.isFinding && window.layout != .chart
            // A row that is still highlighted could not be chosen, and choosing it brings the page back.
            if !window.hasPlacesOpen { selection = nil }
            // It may have been removed while the phone was upright.
            if let pin = renaming, services.places.book.place(withID: pin.id) == nil { renaming = nil }
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "editPlaces") { isEditing = true }
            if renaming == nil, UserDefaults.standard.bool(forKey: "renamePlace") {
                renaming = services.places.all.first { if case .pin = $0.kind { true } else { false } }
            }
            #endif
        }
        .onDisappear {
            isOnScreen = false
            desk.endDrag(animation: nil) {}
            window.setListWords(id, nil)
            // A view that is gone is not told of its own change any more.
            services.listWeather.watch(id, false)
            window.isListBusy = false
        }
        .onChange(of: isWatched, initial: true) { services.listWeather.watch(id, isWatched) }
        .onChange(of: isBusy, initial: true) { window.isListBusy = isBusy }
        .onChange(of: services.places.all) {
            services.listWeather.refresh()
            if services.places.all.isEmpty { isEditing = false }
            if !services.places.all.contains(where: { $0.id == marked }) { marked = nil }
        }
        .onChange(of: openID) { old, new in
            if PlacesColumn.isChosen(new, after: old, among: services.places.all.map(\.id)) { isAskingHere = false }
        }
        .onChange(of: renaming) { if renaming != nil { isAskingHere = false } }
        .onChange(of: window.followed) { (renaming, isEditing, isAskingHere) = (nil, false, false) }
        .onChange(of: search.text) {
            if window.isFinding { window.findWords = search.text }
            townReturn.type(search.text)
            if !search.text.isEmpty { isAskingHere = false }
        }
        .onChange(of: window.isFinding, initial: true) { was, isFinding in find(isFinding, isNew: was != isFinding) }
        .onChange(of: search.outcome) {
            answer = .after(answer, of: search)
            markedHit = hits.first?.id
            if search.outcome != .nothing, townReturn.answer(to: search.text) { openMarkedHit() }
        }
        // The keys belong to what lies over the list, and then to the list again, unless something else ended the road
        // and takes them.
        .onChange(of: window.isShowingRoad) { _, isCovered in
            if isCovered {
                (hadFocus, focus) = (focus == .list, nil)
            } else if hadFocus, focus == nil, !window.isFinding, window.page != .chart {
                focus = .list
            }
        }
        .onChange(of: focus) { old, _ in
            guard old == .field, focus == nil, window.isFinding else { return }
            if knownSearch != window.searches {
                // The list was on its way out when the next search began, and lost the field there.
                search.text = ""
                find(true, isNew: true)
            } else if search.text.isEmpty {
                // The keyboard was put away before anything was typed.
                stopFinding()
            }
        }
        .onChange(of: services.places.book.here != nil) { _, hasHere in
            if hasHere, isAskingHere, !window.isShowingRoad {
                window.isFinding = false
                open(Place.hereID)
            }
            isAskingHere = false
        }
    }

    private func strips(_ plan: PlacesPlan, _ column: PlacesColumn) -> some View {
        PlacesList(
            plan: plan, look: look, size: CGSize(width: column.size.width, height: column.listHeight), safeTop: 0,
            foot: PlacesPlan.lap,
            undo: services.places.removed(in: window) == nil ? 0 : column.undo(undoHeight).covers,
            headHeight: .constant(0), credit: .none, sounds: services.sounds, window: window,
            desk: desk, column: column, marked: focus == .list ? marked : nil, isEditing: editing, open: open,
            act: act, move: { id, change in
                services.places.movePinned(fromOffsets: [change.from], toOffset: change.to)
            }, measure: { stripsHeight = $0 })
            .frame(width: column.size.width, height: column.listHeight)
            .focusable()
            .focused($focus, equals: .list)
            .focusEffectDisabled()
            .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                marked = PlacesColumn.next(
                    press.key == .upArrow ? -1 : 1, from: marked ?? openID, in: plan.strips.map(\.id))
                return .handled
            }
            .onKeyPress(.return) {
                guard let marked else { return .ignored }
                open(marked)
                return .handled
            }
            #if os(macOS)
            .onDeleteCommand { removeMarked(plan) }
            #else
            .onKeyPress(.delete) {
                removeMarked(plan)
                return .handled
            }
            #endif
            .offset(y: column.first)
    }

    private var plan: PlacesPlan {
        PlacesPlan(
            book: desk.arranged(services.places.book), statuses: services.listWeather.statuses, openID: openID,
            isEditing: isEditing, isFrogFirst: desk.isFrogFirst, isColumn: true)
    }

    private func column(_ plan: PlacesPlan) -> PlacesColumn {
        let strips = plan.strips.count
        return PlacesColumn(
            size: CGSize(width: stage.placesWidth, height: stage.size.height), isMac: stage.isMac,
            lead: stage.lead, safeTop: stage.safeTop, keyboard: stage.keyboard, strips: strips,
            bands: plan.items.count - strips,
            ways: (footWay.map { $0.button == nil ? 1 : 2 } ?? 0) + (stage.isMac ? 0 : 1), hasRoad: footWay != nil,
            scale: scale,
            stripsHeight: plan.items.isEmpty ? 0 : stripsHeight, lowHeight: lowHeight, isRenaming: renaming != nil)
    }

    /// On its side a phone goes on with what was under way in its list when it was upright.
    private var isEditing: Bool {
        get { stage.isLow ? window.isEditingPlaces : ownEditing }
        nonmutating set { if stage.isLow { window.isEditingPlaces = newValue } else { ownEditing = newValue } }
    }
    private var editing: Binding<Bool> { Binding { isEditing } set: { isEditing = $0 } }
    private var renaming: Place? {
        get { stage.isLow ? window.renaming : ownRenaming }
        nonmutating set {
            guard stage.isLow else { return ownRenaming = newValue }
            // Set again it would forget what was typed.
            if window.renaming != newValue { window.renaming = newValue }
        }
    }

    /// The strips can be seen. A search needs no weather.
    private var isWatched: Bool {
        isOnScreen && window.showsPlaces && !window.isFinding && window.attention != .hidden
    }

    /// The page's sky shows through the open strip, as in `PlacesList`.
    private var isOpenClear: Bool {
        !window.isFinding && window.hasSky(of: openID)
            && desk.draggedID == nil && (desk.pushedID == nil || desk.pushedID != openID)
    }

    // MARK: What is done with a place

    private func open(_ id: Place.ID) {
        marked = nil
        if renaming != nil {
            renaming = nil
        } else if selection == id {
            // It is on the page already, over which the list may lie.
            if !window.hasPlacesOpen { window.closePlaces() }
        } else {
            selection = id
        }
    }

    private func act(_ action: PlaceAction, _ place: Place) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            // The way back stands where the form for a name does.
            if action == .rename { renaming = place } else if action == .remove { renaming = nil }
            services.places.apply(action, to: place, in: window, undo: undoManager)
        }
    }

    /// Without a marked strip the open one, as in every list that shows what is open.
    private func removeMarked(_ plan: PlacesPlan) {
        guard let id = marked ?? openID, let strip = plan.strips.first(where: { $0.id == id }), !strip.isHere else {
            return
        }
        let ids = plan.strips.map(\.id)
        if marked != nil {
            let next = PlacesColumn.next(1, from: id, in: ids)
            marked = next == id ? PlacesColumn.next(-1, from: id, in: ids) : next
        }
        act(.remove, strip.place)
    }

    // MARK: The search

    private var hits: [TownHit] { if case .found(let hits) = answer { hits } else { [] } }

    /// - Parameter isNew: not one that was on when the list came.
    private func find(_ isFinding: Bool, isNew: Bool) {
        if isFinding {
            if isNew { (renaming, isEditing) = (nil, false) }
            isAskingHere = false
            knownSearch = window.searches
            // The strips go, and with them the finger's hold on one.
            desk.endDrag(animation: nil) {}
            // The list of a phone that was turned.
            search.text = window.findWords
            focus = .field
            #if DEBUG
            if let town = WindowState.askedTown { search.text = town }
            #endif
        } else {
            search.text = ""
            isHereToFind = false
            guard !window.isShowingRoad else { return }
            if isNew || window.page != .chart || !window.isListFromWidth { focus = .list }
        }
    }

    private func stopFinding() {
        guard window.isFinding else { return }
        if isHereToFind, !window.hasPlacesOpen { window.closePlaces() } else { window.isFinding = false }
    }

    private func pressReturn() {
        let isAnswered = search.outcome != .nothing && answer == TownAnswer(search.outcome)
        if townReturn.press(on: search.text, isAnswered: isAnswered) { openMarkedHit() }
    }

    private func openMarkedHit() {
        if let hit = hits.first(where: { $0.id == markedHit }) { choose(hit.place) }
    }

    private func stepThroughHits(_ step: Int) {
        markedHit = PlacesColumn.next(step, from: markedHit, in: hits.map(\.id))
    }

    // MARK: Other ways to a place

    private var way: LocationWay {
        LocationWay(
            isLocating: services.location.isLocating, problem: services.location.problem,
            hasHere: services.places.book.here != nil)
    }

    /// Under the strips, unless the page has them.
    private var footWay: LocationWay? {
        let isSearchingHere = openID == Place.hereID && services.places.book.here == nil
        return stage.hasWaysInList(isSearchingHere: isSearchingHere) ? way : nil
    }

    /// - Parameter isFoot: under the strips, not in a search.
    private func ways(_ way: LocationWay?, isFoot: Bool) -> ColumnWays {
        ColumnWays(
            way: way, palette: look.palette,
            settings: isFoot && !stage.isMac ? { window.isShowingSettings = true } : nil,
            ask: {
                isAskingHere = true
                services.location.ask()
            }, showMap: { window.isShowingMap = true },
            showRoad: isFoot ? { window.isShowingRoad = true } : nil, isLow: stage.isLow)
    }

    // MARK: Escape

    /// What Escape ends before it closes anything on the page.
    private var isBusy: Bool { window.isFinding || renaming != nil || isEditing }

    private func leave() {
        if window.isFinding {
            stopFinding()
        } else if renaming != nil {
            renaming = nil
        } else if isEditing {
            isEditing = false
        } else if !window.hasPlacesOpen {
            window.closePlaces()
        }
    }

    private var escape: some View {
        Button(action: leave) { Text(verbatim: "") }
            .keyboardShortcut(.cancelAction)
            // The form for a name has a button of its own for it.
            .disabled(!isBusy || renaming != nil || window.isShowingRoad)
            .opacity(0)
            .accessibilityHidden(true)
    }
}
