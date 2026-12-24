/// A MET symbol code such as `partlycloudy_day`.
public enum WeatherSymbol: Sendable, Hashable {
    public enum Variant: String, Sendable, Hashable, CaseIterable {
        case day
        case night
        case polarTwilight = "polartwilight"
    }

    case known(WeatherCondition, Variant?)
    /// A code this version does not know, with the original text.
    case unknown(String)

    public init(code: String) {
        let parts = code.split(separator: "_", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 1, let condition = WeatherCondition(rawValue: parts[0]) {
            self = .known(condition, nil)
        } else if parts.count == 2,
                  let condition = WeatherCondition(rawValue: parts[0]),
                  let variant = Variant(rawValue: parts[1]) {
            self = .known(condition, variant)
        } else {
            self = .unknown(code)
        }
    }

    public var code: String {
        switch self {
        case let .known(condition, variant?): "\(condition.rawValue)_\(variant.rawValue)"
        case let .known(condition, nil): condition.rawValue
        case let .unknown(text): text
        }
    }

    public var condition: WeatherCondition? {
        if case let .known(condition, _) = self { condition } else { nil }
    }

    public var variant: Variant? {
        if case let .known(_, variant) = self { variant } else { nil }
    }
}

extension WeatherSymbol: Decodable {
    public init(from decoder: any Decoder) throws {
        self.init(code: try decoder.singleValueContainer().decode(String.self))
    }
}
