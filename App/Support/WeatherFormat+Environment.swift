import SwiftUI
import WeatherFrogKit

/// Where the chosen units are stored.
enum UnitKey {
    static let temperature = "temperatureUnit"
    static let wind = "windUnit"
    static let rain = "rainUnit"
    static let pressure = "pressureUnit"
}

extension EnvironmentValues {
    @Entry var weatherFormat = WeatherFormat()
}

extension View {
    /// Hands the chosen units down, and hands them down again when they change in any window.
    func weatherFormatFromSettings() -> some View {
        modifier(WeatherFormatFromSettings())
    }
}

private struct WeatherFormatFromSettings: ViewModifier {
    @AppStorage(UnitKey.temperature) private var temperature = TemperatureChoice.automatic
    @AppStorage(UnitKey.wind) private var wind = WindChoice.automatic
    @AppStorage(UnitKey.rain) private var rain = RainChoice.automatic
    @AppStorage(UnitKey.pressure) private var pressure = PressureChoice.automatic
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content.environment(\.weatherFormat, WeatherFormat(
            choices: UnitChoices(temperature: temperature, wind: wind, rain: rain, pressure: pressure),
            locale: locale))
    }
}

extension WeatherFormat {
    var rainSymbol: String {
        // "in" for inches would read as the word.
        rainUnit == .inches
            ? String(localized: "inches", comment: "Unit of rain, as in Rain in inches.")
            : UnitLength.millimeters.symbol
    }
}
