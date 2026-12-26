import SwiftUI
#if os(iOS)
import UIKit
#endif

/// "Use my location", and what came of it when nothing did.
struct LocationPrompt: View {
    let location: LocationModel
    var alignment = HorizontalAlignment.center

    var body: some View {
        VStack(alignment: alignment, spacing: 12) {
            if location.isLocating {
                ProgressView("Looking for where you are…")
            } else {
                if let problem = location.problem {
                    LocationProblemView(problem: problem, alignment: alignment)
                }
                Button("Use my location", systemImage: "location") { location.ask() }
                    .buttonStyle(.bordered)
            }
        }
    }
}

private struct LocationProblemView: View {
    let problem: LocationFailure
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 8) {
            Text(message)
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
            if problem == .denied || problem == .switchedOff || problem == .restricted {
                SettingsButton()
            }
        }
    }

    private var message: LocalizedStringResource {
        switch problem {
        case .denied: "WeatherFrog is not allowed to use your location."
        case .restricted: "The use of location is restricted on this device."
        case .switchedOff: "Location Services are switched off."
        case .notAsked, .notFound, .cancelled: "Your location could not be found."
        }
    }
}

private struct SettingsButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Open Settings") {
            #if os(iOS)
            let address = UIApplication.openSettingsURLString
            #else
            let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
            #endif
            if let url = URL(string: address) { openURL(url) }
        }
    }
}
