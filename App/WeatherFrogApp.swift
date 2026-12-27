import SwiftUI

@main
struct WeatherFrogApp: App {
    @State private var services = AppServices.standard()
    #if os(iOS)
    @Environment(\.scenePhase) private var scenePhase
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(services: services)
                .chartGalleryHook()
                .rimGalleryHook()
                .frogGalleryHook()
                .graphGalleryHook()
                .widgetGalleryHook()
                .todaySectionsHook()
                .wideSheetGalleryHook()
                .weatherFormatFromSettings()
            #if os(macOS)
                .frame(minWidth: 360, minHeight: 480)
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 760)
        .windowResizability(.contentMinSize)
        #endif
        .commands { WeatherCommands() }
        #if os(iOS)
        // Nothing looks for the device once the last window is away.
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                services.location.cancel()
                services.alerts.keepWatching()
                services.widgets?.tellNow()
            }
        }
        .backgroundTask(.appRefresh(BackgroundCheck.identifier)) {
            await services.alerts.runInBackground()
            await services.widgets?.tellNow()
        }
        #endif

        #if os(macOS)
        Settings {
            SettingsView(services: services)
        }
        Window("About WeatherFrog", id: "about") {
            AboutView(credit: services.credit)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .commandsRemoved()
        Window("User licence", id: AboutPage.licence.rawValue) {
            LicenceView()
                .frame(minWidth: 360, minHeight: 320)
        }
        .defaultSize(width: 560, height: 700)
        .restorationBehavior(.disabled)
        .commandsRemoved()
        Window("Credits", id: AboutPage.credits.rawValue) {
            CreditsView(credit: services.credit)
                .frame(minWidth: 360, minHeight: 320)
        }
        .defaultSize(width: 420, height: 400)
        .restorationBehavior(.disabled)
        .commandsRemoved()
        #endif
    }
}
