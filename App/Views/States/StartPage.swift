import SwiftUI

/// A phone-sized window without any place, or with "My location" chosen and no position yet.
struct StartPage: View {
    let services: AppServices
    let window: WindowState
    /// There are places, and "My location" is the chosen one.
    let isSearchingHere: Bool
    let look: PhoneLook

    var body: some View {
        if isSearchingHere {
            WithoutWeather(
                name: String(localized: "My location"), window: window, look: look, sounds: services.sounds
            ) {
                LocationPrompt(location: services.location)
                Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
            }
        } else {
            WelcomeView(window: window, location: services.location)
        }
    }
}
