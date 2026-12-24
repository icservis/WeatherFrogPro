/// The unit the temperature scale is labelled in. Forecast values themselves stay in °C.
public enum TemperatureUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case celsius, fahrenheit

    func value(celsius: Double) -> Double {
        switch self {
        case .celsius: celsius
        case .fahrenheit: celsius * 9 / 5 + 32
        }
    }

    /// The narrowest temperature scale, 4 °C written in this unit, so that noise is not blown up.
    var minimumSpan: Double {
        switch self {
        case .celsius: 4
        case .fahrenheit: 7.2
        }
    }
}

/// The unit the rain scale is labelled in. Forecast amounts themselves stay in mm.
public enum RainUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case millimeters, inches

    var millimetersPerUnit: Double {
        switch self {
        case .millimeters: 1
        case .inches: 25.4
        }
    }
}
