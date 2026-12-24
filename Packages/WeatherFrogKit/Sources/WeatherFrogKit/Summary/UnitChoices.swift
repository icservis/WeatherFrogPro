// The units a person can choose. The raw values are what is stored, so do not rename them.

public enum TemperatureChoice: String, Sendable, Hashable, CaseIterable {
    case automatic, celsius, fahrenheit
}

public enum WindChoice: String, Sendable, Hashable, CaseIterable {
    case automatic, metersPerSecond, kilometersPerHour, milesPerHour, knots
}

public enum RainChoice: String, Sendable, Hashable, CaseIterable {
    case automatic, millimeters, inches
}

public enum PressureChoice: String, Sendable, Hashable, CaseIterable {
    case automatic, hectopascals, millibars, inchesOfMercury, millimetersOfMercury
}

public struct UnitChoices: Sendable, Hashable {
    public var temperature: TemperatureChoice
    public var wind: WindChoice
    public var rain: RainChoice
    public var pressure: PressureChoice

    public init(
        temperature: TemperatureChoice = .automatic, wind: WindChoice = .automatic,
        rain: RainChoice = .automatic, pressure: PressureChoice = .automatic
    ) {
        self.temperature = temperature
        self.wind = wind
        self.rain = rain
        self.pressure = pressure
    }
}
