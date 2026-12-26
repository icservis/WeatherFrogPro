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
                isToggleBlue: PlacesColumn.isToggleBlue(under: sky, isDark: colorScheme == .dark),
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
    let isToggleBlue: Bool
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    /// Not the window's: another list may begin to watch before this one ends.
    @State private var id = UUID()
    @State private var isOnScreen = false
    @State private var isEditing = false
    @State private var renaming: Place?
    @State private var desk = PlaceDesk()
    /// The strip that the arrow keys have reached.
    @State private var marked: Place.ID?
    @State private var stripsHeight: CGFloat?
    @State private var lowHeight: CGFloat?

    @State private var search: TownSearch
    @State private var answer: TownAnswer?
    /// The town that Return opens.
    @State private var markedHit: Place.ID?
    /// The list came only for the search, and goes with it.
    @State private var isHereToFind = false
    /// "Use my location" was pressed here, so its weather opens once it is found.
    @State private var isAskingHere = false
    @FocusState private var focus: ColumnFocus?

    @ScaledMetric(relativeTo: .subheadline) private var scale = 1
    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        services: AppServices, window: WindowState, openID: Place.ID?, stage: WideStage, look: PhoneLook,
        isToggleBlue: Bool, selection: Binding<Place.ID?>, choose: @escaping (Place) -> Void
    ) {
        self.services = services
        self.window = window
        self.openID = openID
        self.stage = stage
        self.look = look
        self.isToggleBlue = isToggleBlue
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
                    column: column, palette: look.palette, ways: ways(hasSettings: false),
                    choose: choose, pin: { services.places.pin($0) })
                    .offset(y: column.answersTop)
                    .transition(.opacity)
                    .accessibilitySortPriority(2)
            } else {
                strips(plan, column).transition(.opacity).accessibilitySortPriority(2)
                ColumnFoot(
                    services: services, column: column, palette: look.palette, ways: ways(hasSettings: !stage.isMac),
                    renaming: $renaming, measure: { lowHeight = $0 })
                    .offset(y: column.floor)
                    .transition(.opacity)
                    .accessibilitySortPriority(1)
            }
            ColumnHead(
                window: window, column: column, palette: look.palette, isToggleBlue: isToggleBlue,
                heading: plan.topHeading, isActive: window.isFinding, text: $search.text,
                isEditing: $isEditing, focus: $focus, open: { window.isFinding = true }, close: stopFinding,
                submit: openMarkedHit, step: stepThroughHits)
                .accessibilitySortPriority(3)
        }
        .animation(.easeOut(duration: 0.2), value: window.isFinding)
        .animation(reduceMotion ? nil : .placesSlide, value: renaming)
        .frame(width: column.size.width, height: column.size.height, alignment: .topLeading)
        .background { escape }
        .foregroundStyle(Color(look.palette.ink))
        .tint(Color(look.palette.blue))
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, leave)
        .onAppear {
            isOnScreen = true
            isHereToFind = window.isFinding
            // A row that is still highlighted could not be chosen, and choosing it brings the page back.
            if !window.hasPlacesOpen { selection = nil }
            #if DEBUG
            isEditing = UserDefaults.standard.bool(forKey: "editPlaces")
            if UserDefaults.standard.bool(forKey: "renamePlace") {
                renaming = services.places.all.first { if case .pin = $0.kind { true } else { false } }
            }
            #endif
        }
        .onDisappear {
            isOnScreen = false
            // A view that is gone is not told of its own change any more.
            services.listWeather.watch(id, false)
            window.isListBusy = false
        }
        .onChange(of: isWatched, initial: true) { services.listWeather.watch(id, isWatched) }
        .onChange(of: isBusy, initial: true) { window.isListBusy = isBusy }
        .onChange(of: services.places.all) {
            services.listWeather.refresh()
            if services.places.all.isEmpty { isEditing = false }
        }
        .onChange(of: window.isFinding, initial: true) { find(window.isFinding) }
        .onChange(of: search.outcome) {
            answer = .after(answer, of: search)
            markedHit = hits.first?.id
        }
        .onChange(of: focus) { old, _ in
            // The keyboard was put away before anything was typed.
            if old == .field, focus == nil, search.text.isEmpty { stopFinding() }
        }
        .onChange(of: services.places.book.here != nil) { _, hasHere in
            if hasHere, isAskingHere { open(Place.hereID) }
            isAskingHere = false
        }
    }

    private func strips(_ plan: PlacesPlan, _ column: PlacesColumn) -> some View {
        PlacesList(
            plan: plan, look: look, size: CGSize(width: column.size.width, height: column.listHeight), safeTop: 0,
            foot: PlacesPlan.lap, headHeight: .constant(0), credit: .none, sounds: services.sounds, window: window,
            desk: desk, column: column, marked: focus == .list ? marked : nil, isEditing: $isEditing, open: open,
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
            safeTop: stage.safeTop, keyboard: stage.keyboard, strips: strips, bands: plan.items.count - strips,
            ways: (way.button == nil ? 1 : 2) + (stage.isMac ? 0 : 1), scale: scale,
            stripsHeight: plan.items.isEmpty ? 0 : stripsHeight, lowHeight: lowHeight)
    }

    private var isWatched: Bool { isOnScreen && window.attention != .hidden }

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
            switch action {
            case .rename: renaming = place
            case .remove: services.places.remove(place, undo: undoManager)
            case .pin, .unpin: services.places.apply(action, to: place)
            }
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

    private func find(_ isFinding: Bool) {
        if isFinding {
            renaming = nil
            isEditing = false
            focus = .field
            #if DEBUG
            if let town = WindowState.askedTown { search.text = town }
            #endif
        } else {
            search.text = ""
            isHereToFind = false
            focus = .list
        }
    }

    private func stopFinding() {
        guard window.isFinding else { return }
        if isHereToFind, !window.hasPlacesOpen { window.closePlaces() } else { window.isFinding = false }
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

    private func ways(hasSettings: Bool) -> ColumnWays {
        ColumnWays(
            way: way, palette: look.palette, settings: hasSettings ? { window.isShowingSettings = true } : nil,
            ask: {
                isAskingHere = true
                services.location.ask()
            }, showMap: { window.isShowingMap = true })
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
            .disabled(!isBusy || renaming != nil)
            .opacity(0)
            .accessibilityHidden(true)
    }
}
