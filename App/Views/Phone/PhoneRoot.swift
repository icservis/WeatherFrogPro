import SwiftUI
import WeatherFrogKit

/// Decides what a phone-sized window shows: one page, the buttons over it, and the sheets that rise over both.
struct PhoneRoot: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    /// "My location" is chosen and there is no position yet.
    let isSearchingHere: Bool
    /// The phone lies on its side, where the chart is all there is.
    var isOnSide = false
    @Binding var selection: Place.ID?
    /// Opens a place that was found, on whatever page.
    let choose: (Place) -> Void

    var body: some View {
        PhonePages(
            services: services, weather: weather, window: window, isSearchingHere: isSearchingHere,
            isOnSide: isOnSide, selection: $selection, choose: choose)
            .leavesClock(isCovered: window.isShowingRoad)
            .modifier(OwnAppearance())
    }
}

/// Inside `OwnAppearance`, where the colours are those of the device again.
private struct PhonePages: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    let isSearchingHere: Bool
    let isOnSide: Bool
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.weatherFormat) private var format

    var body: some View {
        // The colours go with the hour, as those of Today.
        TimelineView(QuarterHours()) { context in
            let moment = isSearchingHere || window.opensWithoutWeather ? nil : Moment(
                weather: weather, credit: services.credit.credit, now: context.date + AppClock.offset)
            let hasPlaces = !services.places.all.isEmpty
            let page = PhonePage(
                window: window.page, isFinding: window.isFinding, hasPlaces: services.places.hasPage(in: window),
                isSearchingHere: isSearchingHere, hasWeather: moment != nil)
            let look = look(moment, isStart: page == .start || !hasPlaces)
            ZStack {
                // The safe area is read outside of what moves, or the chart would lie elsewhere on its way.
                GeometryReader { space in
                    ZStack {
                        if let moment, window.page == .chart || isOnSide {
                            chart(moment, in: GraphPage.Room(size: space.size, insets: space.safeAreaInsets))
                                .geometryGroup()
                                .transition(isOnSide || reduceMotion ? .opacity : .move(edge: .bottom))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                }
                .zIndex(1)
                if !isOnSide {
                    PageTurn(page: page, window: window, look: look) { show($0, look) }
                        .overlay {
                            ZStack {
                                if page != .places, hasPlaces {
                                    VStack {
                                        Spacer(minLength: 0)
                                        PhoneFoot(
                                            window: window, hasWeather: moment != nil,
                                            hasChart: moment?.hours.isEmpty == false, palette: look.palette)
                                            // Coming while a sheet still hides the page, they would else lie under
                                            // its rows for VoiceOver's finger.
                                            .accessibilityElement(children: .contain)
                                    }
                                    .ignoresSafeArea(edges: .vertical)
                                    .transition(.opacity)
                                }
                            }
                            // It goes and comes with the places, not from one moment to the next.
                            .animation(.easeOut(duration: 0.25), value: page == .places)
                        }
                        .leavesClock(isCovered: window.page == .chart && moment != nil)
                        // Not `accessibilityHidden(condition)`: a `false` would show what is hidden further in.
                        .accessibilityHidden(true, isEnabled: window.page == .chart && moment != nil)
                }
            }
            // While the window turns, neither page covers all of it.
            .background { Color(look.palette.paper).ignoresSafeArea() }
            .animation(.smooth(duration: 0.4), value: window.page == .chart)
            // Opened anew the chart begins at Now. Gone for a moment without weather it comes back at its hour.
            .onChange(of: window.page == .chart || isOnSide, initial: true) { _, isOpen in
                if !isOpen { window.forgetHour() }
            }
            .modifier(WarningsOverPage(
                moment: moment, isRenewing: weather.isRenewingWarnings, window: window, look: look,
                sounds: services.sounds))
            .raisedSheet(
                isPresented: window.isShowingSettings, isElsewhere: isOnSide, look: look, window: window,
                sounds: services.sounds, close: closeSettings
            ) {
                SettingsPage(
                    services: services, window: window, moment: moment, palette: look.palette, close: closeSettings)
            }
            .raisedSheet(
                isPresented: window.isShowingMap, look: look, window: window, sounds: services.sounds, close: closeMap
            ) {
                MapPage(
                    services: services, window: window, start: weather.place?.coordinate, palette: look.palette,
                    isSeen: window.attention != .hidden, choose: choose, close: closeMap)
            }
        }
    }

    /// The same page however the phone is held, so that it stays at its hour. Opened with the button it has a way
    /// back; where the phone was only turned, turning it back is the way.
    private func chart(_ moment: Moment, in room: GraphPage.Room) -> some View {
        GraphPage(
            placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
            format: format, credit: moment.credit, localTimeNote: moment.localTimeNote,
            hasClose: window.page == .chart, room: room, rest: window.hourRest(for: moment.place.id)
        ) { window.page = .today }
            .modifier(SkyToTheTop())
            .environment(\.isChartFrogAway, window.isFrogOnSheet)
            .accessibilityElement(children: .contain)
            // A phone that was only turned has no page to go back to.
            .accessibilityAction(.escape) { if window.page == .chart { window.page = .today } }
            .id(moment.place.id)
    }

    /// One page takes the place of another at once. The way from one to the next is its own, and with a fade on top of
    /// it one could look through both frogs.
    @ViewBuilder private func show(_ page: PhonePage, _ look: PhoneLook) -> some View {
        switch page {
        case .today:
            TodayPage(weather: weather, credit: services.credit.credit, window: window, sounds: services.sounds)
                .modifier(SkyToTheTop())
                .transition(.identity)
        case .noWeather:
            NoWeatherPage(weather: weather, window: window, look: look, sounds: services.sounds)
                .transition(.identity)
        case .start:
            StartPage(
                services: services, window: window,
                isSearchingHere: isSearchingHere && !services.places.all.isEmpty, look: look)
                .transition(.identity)
        case .places:
            PlacesPage(
                services: services, window: window, openID: isSearchingHere ? Place.hereID : weather.place?.id,
                look: look, selection: $selection, choose: choose)
                .transition(.identity)
        }
    }

    private func look(_ moment: Moment?, isStart: Bool) -> PhoneLook {
        let backdrop = moment?.scenery(format)?.backdrop
        // Without weather he sleeps. While it is on its way he looks out for it.
        let isAsleep = if !isSearchingHere, case .failed = weather.state { true } else { false }
        let sky = backdrop.map(PageSky.weather) ?? (moment != nil ? .weather(.cloud) : isStart ? .weather(.sun) : .off)
        let palette = sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        return PhoneLook(
            palette: palette, mood: isAsleep ? .asleep : backdrop.map(FrogMood.init) ?? .awake)
    }

    private func closeSettings() { window.isShowingSettings = false }
    private func closeMap() { window.isShowingMap = false }
}

/// On the Mac the sky goes on up to the edge of the window, and the page names its place.
struct SkyToTheTop: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .toolbar(removing: .title)
        #else
        content
        #endif
    }
}
