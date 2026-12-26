import SwiftUI
import WeatherFrogKit

/// Decides what a phone-sized window shows: one page, the buttons over it, and the sheets that rise over both.
struct PhoneRoot: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    /// "My location" is chosen and there is no position yet.
    let isSearchingHere: Bool
    @Binding var selection: Place.ID?
    /// Opens a place that was found, on whatever page.
    let choose: (Place) -> Void

    var body: some View {
        PhonePages(
            services: services, weather: weather, window: window, isSearchingHere: isSearchingHere,
            selection: $selection, choose: choose)
            .modifier(OwnAppearance())
    }
}

/// Inside `OwnAppearance`, where the colours are those of the device again.
private struct PhonePages: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    let isSearchingHere: Bool
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        // The colours go with the hour, as those of Today.
        TimelineView(QuarterHours()) { context in
            let moment = isSearchingHere ? nil : Moment(
                weather: weather, credit: services.credit.credit, now: context.date + AppClock.offset)
            let look = look(moment)
            let hasPlaces = !services.places.all.isEmpty
            let page = PhonePage(
                window: window.page, isFinding: window.isFinding, hasPlaces: hasPlaces,
                isSearchingHere: isSearchingHere, hasWeather: moment != nil)
            ZStack {
                show(page, look)
            }
            .overlay {
                if page != .places, hasPlaces {
                    VStack {
                        Spacer(minLength: 0)
                        PhoneFoot(window: window, hasChart: moment?.hours.isEmpty == false, palette: look.palette)
                    }
                    .ignoresSafeArea()
                }
            }
            .modifier(WarningsOverPage(moment: moment, window: window, look: look, sounds: services.sounds))
            .raisedSheet(
                isPresented: window.isShowingSettings, look: look, window: window, sounds: services.sounds,
                close: closeSettings
            ) {
                SettingsPage(window: window, credit: services.credit, palette: look.palette, close: closeSettings)
            }
            .raisedSheet(
                isPresented: window.isShowingMap, look: look, window: window, sounds: services.sounds, close: closeMap
            ) {
                MapPage(
                    services: services, start: weather.place?.coordinate, palette: look.palette, choose: choose,
                    close: closeMap)
            }
        }
    }

    @ViewBuilder private func show(_ page: PhonePage, _ look: PhoneLook) -> some View {
        switch page {
        case .today:
            TodayPage(weather: weather, credit: services.credit.credit, window: window, sounds: services.sounds)
                .modifier(SkyToTheTop())
        case .noWeather:
            NoWeatherPage(weather: weather, window: window, look: look, sounds: services.sounds)
        case .start:
            StartPage(
                services: services, window: window,
                isSearchingHere: isSearchingHere && !services.places.all.isEmpty, look: look)
        case .places:
            PlacesPage(
                services: services, window: window, start: weather.place?.coordinate, look: look,
                selection: $selection, choose: choose)
        }
    }

    private func look(_ moment: Moment?) -> PhoneLook {
        let backdrop = moment?.scenery?.backdrop
        // Without weather he sleeps. While it is on its way he looks out for it.
        let isAsleep = if !isSearchingHere, case .failed = weather.state { true } else { false }
        return PhoneLook(
            palette: Palette(
                backdrop ?? .cloud, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased),
            mood: isAsleep ? .asleep : backdrop.map(FrogMood.init) ?? .awake)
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
