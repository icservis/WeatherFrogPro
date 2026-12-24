import SwiftUI

/// The menu commands, which act on the front window.
struct WeatherCommands: Commands {
    @FocusedValue(WeatherModel.self) private var weather
    @FocusedValue(WindowState.self) private var window

    var body: some Commands {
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
