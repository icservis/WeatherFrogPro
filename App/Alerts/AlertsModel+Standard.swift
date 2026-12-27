import Foundation
import WeatherFrogKit

extension AlertsModel {
    /// The alerts of this build. Call at launch: a tap on a notification is reported right after it.
    static func standard(provider: ForecastProvider, places: PlacesModel, links: LinkPost) -> AlertsModel {
        let refresh = SystemRefresh()
        #if SAMPLE_WEATHER
        let prefix = "sample."
        #else
        let prefix = ""
        #endif
        let model = AlertsModel(
            center: SystemAlertCenter(links: links), refresh: refresh,
            surroundings: Surroundings(
                ready: {
                    while !places.isLoaded, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
                },
                place: { places.alertPlace }, name: PlaceText.name,
                format: { WeatherFormat(choices: UnitChoices(storedIn: SharedGroup.defaults ?? .standard)) },
                forecast: { try await provider.forecast(at: $0) }, now: { AppClock.now }),
            prefix: prefix)
        // One switch in the settings is for these and for the frog. He is silent on a Mac at first, and so are they.
        model.hasSound = FrogSounds().isOn
        #if os(macOS)
        refresh.run = { [weak model] in await model?.runInBackground() }
        model.keepWatching()
        #endif
        #if SAMPLE_WEATHER
        // `-sampleAlert YES` turns the alerts on, which may ask, and shows the next one after five seconds.
        if UserDefaults.standard.bool(forKey: "sampleAlert") {
            Task {
                await model.turnOn()
                await model.sendSample()
            }
        }
        #endif
        return model
    }
}

extension PlacesModel {
    /// Where the person is, as last found, if the app may know that. Otherwise the first place of the list.
    fileprivate var alertPlace: Place? {
        let here = DeviceLocation.isAllowedOrUnasked ? book.here?.place : nil
        return here ?? book.pinned.first ?? book.recent.first?.place
    }
}
