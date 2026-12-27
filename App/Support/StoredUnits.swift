import Foundation
import WeatherFrogKit

/// Where the chosen units are stored.
enum UnitKey {
    static let temperature = "temperatureUnit"
    static let wind = "windUnit"
    static let rain = "rainUnit"
    static let pressure = "pressureUnit"
}

extension UnitChoices {
    init(storedIn defaults: UserDefaults) {
        func choice<Choice: RawRepresentable<String>>(_ key: String, _ standard: Choice) -> Choice {
            defaults.string(forKey: key).flatMap(Choice.init(rawValue:)) ?? standard
        }
        self.init(
            temperature: choice(UnitKey.temperature, .automatic), wind: choice(UnitKey.wind, .automatic),
            rain: choice(UnitKey.rain, .automatic), pressure: choice(UnitKey.pressure, .automatic))
    }

    /// Copies what was chosen before app and widgets shared their settings. A choice made since then stays.
    /// - Parameter own: the app's own settings without launch arguments, which must not be kept.
    static func takeOver(_ own: [String: Any], in shared: UserDefaults) {
        for key in [UnitKey.temperature, UnitKey.wind, UnitKey.rain, UnitKey.pressure]
        where shared.object(forKey: key) == nil {
            if let choice = own[key] { shared.set(choice, forKey: key) }
        }
    }
}
