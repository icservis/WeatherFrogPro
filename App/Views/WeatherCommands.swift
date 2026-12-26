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
        CommandGroup(replacing: .sidebar) {
            Button { window?.togglePlaces() } label: { PlacesToggleTitle(isShown: window?.showsPlaces == true) }
                .keyboardShortcut("s", modifiers: [.command, .control])
                .disabled(window == nil)
            Divider()
            Button("Refresh") {
                if let weather, let window { Task { await window.refresh(weather) } }
            }
                .keyboardShortcut("r")
                .disabled(weather?.place == nil)
            Button("Find a Town…") { window?.isFinding = true }
                .keyboardShortcut("f")
                .disabled(window == nil)
        }
    }
}

/// What the button and the command for the list say.
struct PlacesToggleTitle: View {
    let isShown: Bool

    var body: some View { title }

    var title: Text {
        isShown
            ? Text("Hide Places", comment: "Menu command and button that close the list of places beside the weather.")
            : Text("Show Places", comment: "Menu command that opens the list of places beside the weather.")
    }
}
