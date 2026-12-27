/// The unit temperatures are shown in. Forecast values themselves stay in °C.
public enum TemperatureUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case celsius, fahrenheit

    func value(celsius: Double) -> Double {
        switch self {
        case .celsius: celsius
        case .fahrenheit: celsius * 9 / 5 + 32
        }
    }
}

/// The unit rain is shown in. Forecast amounts themselves stay in mm.
public enum RainUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case millimeters, inches

    var millimetersPerUnit: Double {
        switch self {
        case .millimeters: 1
        case .inches: 25.4
        }
    }
}
