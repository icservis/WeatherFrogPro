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
        // The system's own command only says that there is no help.
        CommandGroup(replacing: .help) {
            ForEach(SitePage.allCases, id: \.self) { page in
                Link(destination: page.url) { Text(page.title) }
            }
            Divider()
            Button("User licence") { openWindow(id: AboutPage.licence.rawValue) }
            Button("Credits") { openWindow(id: AboutPage.credits.rawValue) }
        }
        #else
        // The system's own command leaves the app.
        CommandGroup(replacing: .appSettings) {
            Button("Settings") { window?.isShowingSettings = true }
                .keyboardShortcut(",")
                .disabled(window == nil)
        }
        #endif
        CommandGroup(replacing: .sidebar) {
            Button { window?.togglePlaces() } label: { PlacesToggleTitle(isShown: isShowingPlaces) }
                .keyboardShortcut("s", modifiers: [.command, .control])
                .disabled(window == nil)
            Button { window?.toggleChart() } label: { chartTitle }
                .keyboardShortcut("c", modifiers: [.command, .control])
                .disabled(!hasChart)
            Divider()
            Button("Refresh") {
                if let weather, let window { Task { await window.refresh(weather) } }
            }
                .keyboardShortcut("r")
                .disabled(weather?.place == nil)
            Button("Find a Town…") { window?.isFinding = true }
                .keyboardShortcut("f")
                .disabled(window == nil)
            Button { window?.isShowingRoad = true } label: {
                Text("Weather on the Road…", comment: "Menu command that opens the weather on a drive.")
            }
                .keyboardShortcut("r", modifiers: [.command, .control])
                .disabled(window == nil)
        }
    }

    /// Under the road it cannot be seen, and the command brings it out.
    private var isShowingPlaces: Bool { window?.showsPlaces == true && window?.isShowingRoad == false }

    private var chartTitle: Text {
        window?.page == .chart
            ? Text("Hide Chart", comment: "Menu command that closes the chart of the next 72 hours.")
            : Text("Show Chart", comment: "Menu command that opens the chart of the next 72 hours.")
    }

    /// A phone on its side shows it anyway.
    private var hasChart: Bool {
        guard let window, window.layout != .chart, case .forecast(let forecast) = weather?.state else { return false }
        return forecast.hours?.value.isEmpty == false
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
