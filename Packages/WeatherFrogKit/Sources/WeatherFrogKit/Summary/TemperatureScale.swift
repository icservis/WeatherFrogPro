import Foundation

/// Red, green and blue in linear light, from 0 to 1.
public struct LinearColor: Sendable, Hashable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// From an sRGB value such as 0xff8a12.
    public init(sRGB hex: UInt32) {
        func linear(_ shift: UInt32) -> Double {
            let value = Double((hex >> shift) & 0xff) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        self.init(red: linear(16), green: linear(8), blue: linear(0))
    }

    fileprivate func mixed(with other: LinearColor, share: Double) -> LinearColor {
        func mix(_ from: Double, _ to: Double) -> Double { from + (to - from) * share }
        return LinearColor(
            red: mix(red, other.red), green: mix(green, other.green), blue: mix(blue, other.blue))
    }
}

/// The colour of a temperature, the same wherever one is drawn.
public enum TemperatureScale {
    private static let stops: [(celsius: Double, color: LinearColor)] = [
        (-28, 0x6a5be0), (-16, 0x4a7ff0), (-4, 0x37a7ee), (6, 0x1fb7b4), (14, 0x3dbb58),
        (21, 0xb6cb1f), (26, 0xffbd0a), (32, 0xff8a12), (38, 0xf4512c), (44, 0xd11f4b),
    ].map { ($0.0, LinearColor(sRGB: $0.1)) }

    /// Mixed between the two nearest stops; beyond the ends the end colour stays.
    public static func color(celsius: Double) -> LinearColor {
        guard let upper = stops.firstIndex(where: { celsius < $0.celsius }) else {
            // Not a number is below no stop either.
            return celsius.isNaN ? stops[0].color : stops[stops.count - 1].color
        }
        guard upper > 0 else { return stops[0].color }
        let low = stops[upper - 1]
        let high = stops[upper]
        return low.color.mixed(with: high.color, share: (celsius - low.celsius) / (high.celsius - low.celsius))
    }
}
