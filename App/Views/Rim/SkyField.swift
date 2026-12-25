import Foundation
import WeatherFrogKit

/// One soft field of light in the sky.
struct SkyField: Sendable, Hashable {
    /// Its middle: 0 to 1 across the page, and from the top of the page to the rim of the sheet.
    var x, y: Double
    var color: LinearColor
    /// How far it reaches, in the same measure.
    var width, height: Double

    init(x: Double, y: Double, _ hex: UInt32, width: Double, height: Double) {
        self.x = x
        self.y = y
        color = LinearColor(hex: hex)
        self.width = width
        self.height = height
    }

    /// The light of all the fields together at one point.
    static func light(of fields: [SkyField], x: Double, y: Double) -> LinearColor {
        var red = 0.0, green = 0.0, blue = 0.0, total = 0.0
        for field in fields {
            let across = pow((x - field.x) / field.width, 2) * 0.4
            let down = pow((y - field.y) / field.height, 2) * 0.5
            // Never quite nothing, or a point far from every field would have no colour.
            let share = exp(-(across + down)) + 1e-6
            red += field.color.red * share
            green += field.color.green * share
            blue += field.color.blue * share
            total += share
        }
        return LinearColor(red: red / total, green: green / total, blue: blue / total)
    }

    static func fields(_ backdrop: Backdrop, isDark: Bool) -> [SkyField] {
        isDark ? dark(backdrop) : light(backdrop)
    }

    private static func light(_ backdrop: Backdrop) -> [SkyField] {
        switch backdrop {
        case .sun:
            [
                SkyField(x: 0, y: 0.02, 0x7dbdf3, width: 0.34, height: 0.34),
                SkyField(x: 1, y: 0, 0x3d93e4, width: 0.4, height: 0.4),
                SkyField(x: 1.05, y: 0.5, 0x8cc8f4, width: 0.34, height: 0.34),
                SkyField(x: 0.45, y: 0.42, 0xc4e1f6, width: 0.26, height: 0.26),
                SkyField(x: -0.05, y: 0.82, 0xffd08a, width: 0.34, height: 0.34),
                SkyField(x: 0.35, y: 1, 0xffeac6, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 1, 0xd6ebf4, width: 0.3, height: 0.3),
            ]
        case .heat:
            [
                SkyField(x: 0, y: 0, 0xcfe3ea, width: 0.34, height: 0.34),
                SkyField(x: 0.95, y: 0.06, 0xfffbe6, width: 0.32, height: 0.32),
                SkyField(x: 0.5, y: 0.4, 0xfff2bf, width: 0.3, height: 0.3),
                SkyField(x: -0.05, y: 0.7, 0xffdc85, width: 0.34, height: 0.34),
                SkyField(x: 1, y: 0.7, 0xffe79a, width: 0.3, height: 0.3),
                SkyField(x: 0.4, y: 1.05, 0xffc65c, width: 0.28, height: 0.28),
            ]
        case .rain:
            [
                SkyField(x: 0, y: 0, 0x27403f, width: 0.36, height: 0.36),
                SkyField(x: 1, y: 0.05, 0x3a5557, width: 0.34, height: 0.34),
                SkyField(x: 0.7, y: 0.45, 0x46605f, width: 0.3, height: 0.3),
                SkyField(x: 0, y: 0.6, 0x38544f, width: 0.32, height: 0.32),
                SkyField(x: 0.25, y: 1.08, 0x82998f, width: 0.34, height: 0.26),
                SkyField(x: 1, y: 1.05, 0x5d7673, width: 0.34, height: 0.3),
            ]
        case .night:
            [
                SkyField(x: 0, y: 0, 0x050819, width: 0.4, height: 0.4),
                SkyField(x: 1, y: 0.1, 0x0a1130, width: 0.36, height: 0.36),
                SkyField(x: 0.5, y: 0.5, 0x111d48, width: 0.3, height: 0.3),
                SkyField(x: 0.9, y: 0.78, 0x1b2452, width: 0.3, height: 0.3),
                SkyField(x: 0.1, y: 1.12, 0xd27a3e, width: 0.42, height: 0.15),
                SkyField(x: 0.85, y: 1.14, 0x7a4650, width: 0.4, height: 0.13),
            ]
        case .frost:
            [
                SkyField(x: 0, y: 0, 0x152846, width: 0.38, height: 0.38),
                SkyField(x: 1, y: 0, 0x26436c, width: 0.36, height: 0.36),
                SkyField(x: 0.4, y: 0.45, 0x456490, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 0.62, 0x4f6c9b, width: 0.3, height: 0.3),
                SkyField(x: 0.05, y: 0.7, 0x6a7aa8, width: 0.26, height: 0.26),
                SkyField(x: 0.1, y: 1.04, 0xd08f9f, width: 0.42, height: 0.16),
                SkyField(x: 0.9, y: 1.08, 0xb58aa8, width: 0.42, height: 0.15),
            ]
        case .cloud:
            [
                SkyField(x: 0, y: 0, 0xaebccb, width: 0.34, height: 0.34),
                SkyField(x: 1, y: 0, 0x93a6b8, width: 0.36, height: 0.36),
                SkyField(x: 0.45, y: 0.4, 0xd3dbe2, width: 0.28, height: 0.28),
                SkyField(x: 1.02, y: 0.6, 0xb9c5d0, width: 0.3, height: 0.3),
                SkyField(x: -0.05, y: 0.75, 0xdfe3e6, width: 0.32, height: 0.32),
                SkyField(x: 0.4, y: 1.05, 0xf0ece6, width: 0.3, height: 0.28),
                SkyField(x: 1, y: 1.05, 0xd8dde1, width: 0.3, height: 0.3),
            ]
        }
    }

    private static func dark(_ backdrop: Backdrop) -> [SkyField] {
        switch backdrop {
        case .sun:
            [
                SkyField(x: 0, y: 0.02, 0x1c64b2, width: 0.34, height: 0.34),
                SkyField(x: 1, y: 0, 0x0b4189, width: 0.4, height: 0.4),
                SkyField(x: 1.05, y: 0.5, 0x1c66b0, width: 0.34, height: 0.34),
                SkyField(x: 0.45, y: 0.42, 0x1d62a8, width: 0.26, height: 0.26),
                SkyField(x: -0.05, y: 0.88, 0x3674a9, width: 0.28, height: 0.28),
                SkyField(x: 0.35, y: 1.06, 0x5d98bf, width: 0.22, height: 0.22),
                SkyField(x: 1, y: 1, 0x2f76b0, width: 0.3, height: 0.3),
            ]
        case .heat:
            [
                SkyField(x: 0, y: 0, 0xdcae6e, width: 0.34, height: 0.34),
                SkyField(x: 0.95, y: 0.06, 0xffd583, width: 0.32, height: 0.32),
                SkyField(x: 0.5, y: 0.4, 0xf7b647, width: 0.3, height: 0.3),
                SkyField(x: -0.05, y: 0.7, 0xee9029, width: 0.34, height: 0.34),
                SkyField(x: 1, y: 0.7, 0xf5a136, width: 0.3, height: 0.3),
                SkyField(x: 0.4, y: 1.05, 0xe07420, width: 0.28, height: 0.28),
            ]
        case .rain:
            [
                SkyField(x: 0, y: 0, 0x152625, width: 0.36, height: 0.36),
                SkyField(x: 1, y: 0.05, 0x203536, width: 0.34, height: 0.34),
                SkyField(x: 0.7, y: 0.45, 0x294241, width: 0.3, height: 0.3),
                SkyField(x: 0, y: 0.6, 0x203734, width: 0.32, height: 0.32),
                SkyField(x: 0.25, y: 1.08, 0x53695f, width: 0.34, height: 0.26),
                SkyField(x: 1, y: 1.05, 0x3a514e, width: 0.34, height: 0.3),
            ]
        case .night:
            [
                SkyField(x: 0, y: 0, 0x04061a, width: 0.4, height: 0.4),
                SkyField(x: 1, y: 0.1, 0x080e2a, width: 0.36, height: 0.36),
                SkyField(x: 0.5, y: 0.5, 0x0e183f, width: 0.3, height: 0.3),
                SkyField(x: 0.9, y: 0.78, 0x171e48, width: 0.3, height: 0.3),
                SkyField(x: 0.1, y: 1.12, 0xb0602c, width: 0.42, height: 0.15),
                SkyField(x: 0.85, y: 1.14, 0x663944, width: 0.4, height: 0.13),
            ]
        case .frost:
            [
                SkyField(x: 0, y: 0, 0x0e1c38, width: 0.38, height: 0.38),
                SkyField(x: 1, y: 0, 0x1a3153, width: 0.36, height: 0.36),
                SkyField(x: 0.4, y: 0.45, 0x304a74, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 0.62, 0x395380, width: 0.3, height: 0.3),
                SkyField(x: 0.05, y: 0.7, 0x4f5c88, width: 0.26, height: 0.26),
                SkyField(x: 0.1, y: 1.04, 0xa86a7c, width: 0.42, height: 0.16),
                SkyField(x: 0.9, y: 1.08, 0x8d6a88, width: 0.42, height: 0.15),
            ]
        case .cloud:
            [
                SkyField(x: 0, y: 0, 0x2b3844, width: 0.36, height: 0.36),
                SkyField(x: 1, y: 0, 0x1e2934, width: 0.36, height: 0.36),
                SkyField(x: 0.5, y: 0.42, 0x3a4856, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 0.65, 0x334250, width: 0.3, height: 0.3),
                SkyField(x: 0, y: 0.7, 0x435260, width: 0.3, height: 0.3),
                SkyField(x: 0.3, y: 1.06, 0x717a82, width: 0.34, height: 0.24),
                SkyField(x: 1, y: 1.05, 0x56626d, width: 0.3, height: 0.28),
            ]
        }
    }
}
