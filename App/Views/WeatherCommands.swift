import SwiftUI

/// The menu commands, which act on the front window.
struct WeatherCommands: Commands {
    @FocusedValue(WeatherModel.self) private var weather
    @FocusedValue(WindowState.self) private var window

    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    var body: some Commands {
        #if os(macOS)
        CommandGroup(replacing: .appInfo) {
            Button("About WeatherFrog") { openWindow(id: "about") }
        }
        #endif
        SidebarCommands()
        CommandGroup(after: .sidebar) {
            Button("Refresh") { weather?.tryAgain() }
                .keyboardShortcut("r")
                .disabled(weather?.place == nil)
            Button("Find a Town…") { window?.isFinding = true }
                .keyboardShortcut("f")
                .disabled(window == nil)
        }
    }
}
