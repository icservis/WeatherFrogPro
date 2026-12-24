import SwiftUI
import WeatherFrogKit

/// The four choices of units. Each says what automatic means here and now.
struct UnitSettingsSection: View {
    @AppStorage(UnitKey.temperature) private var temperature = TemperatureChoice.automatic
    @AppStorage(UnitKey.wind) private var wind = WindChoice.automatic
    @AppStorage(UnitKey.rain) private var rain = RainChoice.automatic
    @AppStorage(UnitKey.pressure) private var pressure = PressureChoice.automatic
    @Environment(\.locale) private var locale

    var body: some View {
        let automatic = WeatherFormat(locale: locale).units
        Section("Units") {
            Group {
                Picker("Temperature", selection: $temperature) {
                    ForEach(TemperatureChoice.allCases, id: \.self) { choice in
                        ChoiceTitle(symbol: choice.symbol, automatic: automatic.temperature.symbol)
                    }
                }
                Picker("Wind", selection: $wind) {
                    ForEach(WindChoice.allCases, id: \.self) { choice in
                        ChoiceTitle(symbol: choice.symbol, automatic: automatic.wind.symbol)
                    }
                }
                Picker(selection: $rain) {
                    ForEach(RainChoice.allCases, id: \.self) { choice in
                        ChoiceTitle(symbol: choice.symbol, automatic: automatic.rain.symbol)
                    }
                } label: {
                    Text("settings.rain", comment: "Setting: the unit in which rain and snow amounts are shown.")
                }
                Picker("Pressure", selection: $pressure) {
                    ForEach(PressureChoice.allCases, id: \.self) { choice in
                        ChoiceTitle(symbol: choice.symbol, automatic: automatic.pressure.symbol)
                    }
                }
            }
            .modifier(LargeTextPickerStyle())
        }
    }
}

/// A menu cuts its value short at the largest text, so the choices then get a page of their own.
private struct LargeTextPickerStyle: ViewModifier {
    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content.pickerStyle(.navigationLink)
        } else {
            content
        }
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

private struct ChoiceTitle: View {
    /// `nil` for the automatic choice.
    let symbol: String?
    let automatic: String?

    var body: some View {
        if let symbol {
            Text(verbatim: symbol)
        } else {
            Text("Automatic (\(automatic ?? ""))", comment: "A choice of unit. The variable is the unit it means now, such as m/s.")
        }
    }
}

extension TemperatureChoice {
    fileprivate var symbol: String? {
        switch self {
        case .automatic: nil
        case .celsius: "°C"
        case .fahrenheit: "°F"
        }
    }
}

extension WindChoice {
    fileprivate var symbol: String? {
        switch self {
        case .automatic: nil
        case .metersPerSecond: "m/s"
        case .kilometersPerHour: "km/h"
        case .milesPerHour: "mph"
        case .knots: String(localized: "knots", comment: "Unit of wind speed.")
        }
    }
}

extension RainChoice {
    fileprivate var symbol: String? {
        switch self {
        case .automatic: nil
        case .millimeters: "mm"
        case .inches: String(localized: "inches", comment: "Unit of rain, as in Rain in inches.")
        }
    }
}

extension PressureChoice {
    fileprivate var symbol: String? {
        switch self {
        case .automatic: nil
        case .hectopascals: "hPa"
        case .millibars: "mbar"
        case .inchesOfMercury: "inHg"
        case .millimetersOfMercury: "mmHg"
        }
    }
}
