import SwiftUI

@main
struct WeatherFrogApp: App {
    @State private var services = AppServices.standard()

    var body: some Scene {
        WindowGroup {
            RootView(services: services)
                .chartGalleryHook()
            #if os(macOS)
                .frame(minWidth: 360, minHeight: 480)
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 760)
        .windowResizability(.contentMinSize)
        #endif
        .commands { WeatherCommands() }
    }
}
