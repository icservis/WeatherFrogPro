import SwiftUI
import WeatherFrogKit

/// The places of a phone-sized window, each a strip of its own sky, and on the low sheet the search among all
/// towns, which `window.isFinding` starts.
struct PlacesPage: View {
    let services: AppServices
    let window: WindowState
    /// The place whose weather the window shows.
    let openID: Place.ID?
    let look: PhoneLook
    /// Not in a wide window on the Mac, where the settings have a window of their own.
    var hasSettings = true
    /// Set in a wide window, which has no buttons at its foot that lead back to the weather.
    var close: (() -> Void)?
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    /// Not the window's: when that gets wider, the list beside the weather comes before this one goes, which
    /// would stop the weather of both.
    @State private var id = UUID()
    @State private var isOnScreen = false
    @State private var footHeight: CGFloat = 214
    /// From the safe area down to the first edge, with large text further than planned.
    @State private var headHeight: CGFloat = 94
    @State private var undoHeight = FootStand.height
    @State private var desk = PlaceDesk()
    /// The page as it was when a place was opened. That place has its own colours and stands elsewhere in the
    /// list at once, but not on a page that goes.
    @State private var held: (plan: PlacesPlan, look: PhoneLook)?
    @Environment(\.weatherFormat) private var format
    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var window = window
        let plan = held?.plan ?? plan
        let look = held?.look ?? look
        GeometryReader { space in
            let insets = space.safeAreaInsets
            // The keyboard is among the insets.
            let size = CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom)
            // On its side a phone would show a single word of the largest texts, and nothing over the keyboard.
            let isLow = size.height < 480
            let foot = footHeight + (plan.isFrogBelow ? PlacesPlan.frogRise : 0)
            ZStack {
                PlacesList(
                    plan: plan, look: look, size: size, safeTop: insets.top,
                    foot: foot, undo: services.places.removed(in: window) == nil ? 0 : undoHeight + FootStand.gap,
                    headHeight: $headHeight, credit: services.credit.credit, sounds: services.sounds, window: window,
                    desk: desk, hasSettings: hasSettings, close: close, isEditing: $window.isEditingPlaces, open: open,
                    act: act, move: move)
                    .dynamicTypeSize(...(isLow ? DynamicTypeSize.accessibility2 : .accessibility5))
                UndoCapsule(places: services.places, window: window, palette: look.palette, height: $undoHeight)
                    .dynamicTypeSize(...(isLow ? DynamicTypeSize.xxxLarge : .accessibility2))
                    .padding(.horizontal, FootStand.margin)
                    .padding(.bottom, foot + FootStand.gap)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                PlacesFoot(
                    services: services, window: window, look: look, size: size, safeTop: insets.top,
                    headHeight: headHeight, inset: insets.bottom, hasHere: services.places.book.here != nil,
                    hasFrog: plan.isFrogBelow, restHeight: $footHeight, find: find,
                    openHere: { open(Place.hereID) })
                    .dynamicTypeSize(...(isLow ? DynamicTypeSize.xxxLarge : .accessibility5))
            }
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea(edges: .vertical)
        }
        .background { escape }
        .background { Color(look.palette.paper).ignoresSafeArea() }
        .foregroundStyle(Color(look.palette.ink))
        .tint(Color(look.palette.blue))
        .modifier(SkyToTheTop())
        .clockScheme(look.palette.isDark ? .dark : .light)
        // So that every place and button on it answers, too.
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, leave)
        .onAppear {
            isOnScreen = true
            // A row that is still highlighted could not be chosen.
            selection = nil
            // It may have been removed on the page of a phone that lies on its side.
            if let pin = window.renaming, services.places.book.place(withID: pin.id) == nil { window.renaming = nil }
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "editPlaces") { window.isEditingPlaces = true }
            if UserDefaults.standard.bool(forKey: "renamePlace") {
                window.renaming = services.places.all.first { if case .pin = $0.kind { true } else { false } }
            }
            #endif
        }
        .onDisappear {
            isOnScreen = false
            // A view that is gone is not told of its own change any more.
            services.listWeather.watch(id, false)
        }
        .onChange(of: isWatched, initial: true) { services.listWeather.watch(id, isWatched) }
        .onChange(of: services.places.all) { services.listWeather.refresh() }
        // Called back while it was going. A row that is still highlighted could not be chosen again.
        .onChange(of: isLeft) { if !isLeft { (held, selection) = (nil, nil) } }
    }

    private var plan: PlacesPlan {
        PlacesPlan(
            book: desk.arranged(services.places.book), statuses: services.listWeather.statuses, openID: openID,
            isEditing: window.isEditingPlaces, isFrogFirst: desk.isFrogFirst,
            isAsking: window.page == .places || !window.isFinding)
    }

    /// Not for a search from another page, which needs no weather.
    private var isWatched: Bool { isOnScreen && window.page == .places && window.attention != .hidden }
    private var isLeft: Bool { window.page != .places && !window.isFinding }

    private func open(_ id: Place.ID) {
        if window.renaming != nil {
            window.renaming = nil
            return
        }
        let sky = plan.strips.first { $0.id == id }?.sky(format)
        window.strip = desk.frameInWindow(id).map { ($0, sky, SmallSky.aside(of: id)) }
        // The page that waits for its weather goes on with the sky that grew, and not with that of the place before.
        window.lastSky = sky.map { .weather($0.backdrop) }
        held = (plan, look)
        window.isFinding = false
        selection = id
    }

    /// A town from the search has no strip that could grow.
    private func find(_ place: Place) {
        window.strip = nil
        held = (plan, look)
        choose(place)
    }

    private func leave() {
        if window.isFinding {
            window.isFinding = false
        } else if window.isEditingPlaces {
            window.isEditingPlaces = false
        } else {
            window.page = .today
        }
    }

    /// For the keys of a Mac or an iPad whose window is as narrow as a phone. What lies over the list and the form
    /// for a name have a button of their own for it.
    private var escape: some View {
        Button(action: leave) { Text(verbatim: "") }
            .keyboardShortcut(.cancelAction)
            .disabled(
                isLeft || window.isShowingSettings || window.isShowingMap || window.isShowingRoad
                    || window.renaming != nil)
            .opacity(0)
            .accessibilityHidden(true)
    }

    private func act(_ action: PlaceAction, _ place: Place) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            // The way back stands where the form for a name does.
            if action == .rename { window.renaming = place } else if action == .remove { window.renaming = nil }
            services.places.apply(action, to: place, in: window, undo: undoManager)
        }
    }

    private func move(_ id: Place.ID, _ change: (from: Int, to: Int)) {
        services.places.movePinned(fromOffsets: [change.from], toOffset: change.to)
    }
}
