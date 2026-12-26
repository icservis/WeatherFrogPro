import CoreGraphics
import Foundation
import WeatherFrogKit

/// The sky over the hours of the chart: day, dusk, night and grey weather side by side.
struct HourSky: Sendable, Hashable {
    let backdrop: Backdrop
    let isDark: Bool
    private let colors: Colors
    private let place: Coordinate
    private let start: Date
    /// How grey each hour is, from 0 to 1. A missing hour is as grey as the one before it.
    private let grey: [Double]
    /// Half the way the sun moves up and down in a day, as a sine.
    private let swing: Double
    /// Solar noon, in hours after the start.
    private let noon: Double
    /// The sun stays below the horizon.
    let isPolarNight: Bool

    init(
        backdrop: Backdrop, isDark: Bool, place: Coordinate, start: Date, conditions: [Int: WeatherCondition]
    ) {
        self.backdrop = backdrop
        self.isDark = isDark
        colors = Colors(backdrop, isDark: isDark)
        self.place = place
        self.start = start

        var last = 0.0
        grey = (0..<GraphStage.hourCount).map { slot in
            last = conditions[slot].map { Self.grey($0, under: backdrop) } ?? last
            return last
        }

        let heights = (0..<144).map { Self.sine(at: start.addingTimeInterval(Double($0) * 600), place) }
        let (high, low) = (heights.max() ?? 1, heights.min() ?? 0)
        // Near the poles the sun hardly moves; its small steps must not look like a whole day.
        swing = max((high - low) / 2, 0.32)
        noon = Double(heights.firstIndex(of: high) ?? 0) / 6
        isPolarNight = high <= 0
    }

    private static func sine(at date: Date, _ place: Coordinate) -> Double {
        sin(SunHeight.degrees(at: date, place: place) * .pi / 180) - sin(SunHeight.horizon * .pi / 180)
    }

    private static func grey(_ condition: WeatherCondition, under backdrop: Backdrop) -> Double {
        // The days of a cloudy page are grey already.
        let isCloudy = backdrop == .cloud
        return switch condition {
        case .clear, .mostlyClear, .wind, .heat, .cold: 0
        case .partlyCloudy: isCloudy ? 0 : 0.3
        case .mostlyCloudy: isCloudy ? 0 : 0.6
        case .cloudy, .fog, .haze, .unknown: isCloudy ? 0 : 0.85
        case .drizzle: isCloudy ? 0.8 : 0.9
        case .rain, .heavyRain, .freezingRain, .sleet, .hail, .lightSnow, .snow, .heavySnow, .thunderstorm,
             .severeStorm: 1
        }
    }

    /// Where the sun stands: 0 on the horizon, about 1 at noon, about -1 at midnight.
    func sun(_ slot: Double) -> Double {
        Self.sine(at: start.addingTimeInterval(slot * 3600), place) / swing
    }

    /// The grey of an hour, blurred into its neighbours.
    func grey(_ slot: Double) -> Double {
        var sum = 0.0, total = 0.0
        for near in Int((slot - 5).rounded(.up))...Int((slot + 5).rounded(.down)) {
            let share = exp(-pow((Double(near) - slot) / 1.9, 2))
            sum += grey[min(max(near, 0), grey.count - 1)] * share
            total += share
        }
        return sum / total
    }

    /// How dark the stars find it, from 0 to 1.
    func stars(_ slot: Double) -> Double {
        let sun = sun(slot)
        if isPolarNight, sun > -0.8 { return 0 }
        return min(max((-sun - 0.12) / 0.25, 0), 1) * (1 - grey(slot))
    }

    /// The colours at the top and at the horizon.
    func column(_ slot: Double) -> (upper: LinearColor, lower: LinearColor) {
        let slot = min(max(slot, 0), Double(GraphStage.hourCount - 1))
        let sun = sun(slot)
        let light = min(max((sun + 0.42) / 0.8, 0), 1)
        let day = light * light * (3 - 2 * light)
        let grey = grey(slot)
        let veil = backdrop == .cloud ? 1 : grey
        func near(_ height: Double, _ width: Double) -> Double { exp(-pow((sun - height) / width, 2)) }
        let glow = near(0.07, 0.19) * (1 - veil * 0.7)
        let dusk = near(-0.2, 0.22) * (1 - veil * 0.5)
        let away = (slot - noon + 12).truncatingRemainder(dividingBy: 24)
        let polar = isPolarNight ? exp(-pow(((away < 0 ? away + 24 : away) - 12) / 3.4, 2)) * 0.8 : 0

        func mix(_ part: KeyPath<Pair, LinearColor>, glow: Double) -> LinearColor {
            colors.night[keyPath: part].mixed(colors.greyNight[keyPath: part], grey)
                .mixed(
                    colors.day[keyPath: part]
                        .mixed(colors.greyDay[keyPath: part], backdrop == .heat ? grey * 0.2 : grey), day)
                .mixed(colors.dusk[keyPath: part], dusk * 0.8)
                .mixed(colors.glow[keyPath: part], glow)
                .mixed(colors.polarNoon[keyPath: part], polar)
        }
        return (mix(\.upper, glow: glow * 0.22), mix(\.lower, glow: glow * 0.85))
    }

    /// How much of the lower colour there is at a share of the way down to the horizon.
    static func fall(_ share: Double) -> Double { pow(min(max(share, 0), 1), 1.15) }

    func light(_ slot: Double, down share: Double) -> LinearColor {
        let (upper, lower) = column(slot)
        return upper.mixed(lower, Self.fall(share))
    }

    /// The colours of a shade behind words that neither ink fits: night under white ones, day under dark ones.
    func shade(underWhite isWhite: Bool, down share: Double) -> LinearColor {
        let (upper, lower) = isWhite
            ? (colors.night.upper.mixed(colors.dusk.upper, 0.5), colors.night.lower.mixed(colors.dusk.lower, 0.5))
            : (colors.day.upper, colors.day.lower)
        return upper.mixed(lower, Self.fall(share))
    }

    // MARK: Colours

    private struct Pair: Sendable, Hashable {
        let upper, lower: LinearColor

        init(_ upper: UInt32, _ lower: UInt32) {
            self.upper = LinearColor(hex: upper)
            self.lower = LinearColor(hex: lower)
        }
    }

    private struct Colors: Sendable, Hashable {
        let day, greyDay, night, greyNight, glow, dusk: Pair
        let polarNoon = Pair(0x1d3a68, 0x7d83b4)

        init(_ backdrop: Backdrop, isDark: Bool) {
            greyDay = isDark ? Pair(0x223938, 0x4b625b) : Pair(0x3d5857, 0x8ea49a)
            day = switch backdrop {
            case .heat: isDark ? Pair(0xeca23a, 0xffcb74) : Pair(0xffe08c, 0xfff3cc)
            case .rain: greyDay
            case .cloud: isDark ? Pair(0x232f3b, 0x4c5a67) : Pair(0xa3b3c3, 0xdfe3e6)
            case .sun, .night, .frost: isDark ? Pair(0x1558a6, 0x5a9bcb) : Pair(0x3f96e6, 0xcfe7f5)
            }
            night = isDark ? Pair(0x050a20, 0x141d47) : Pair(0x070e2b, 0x22306c)
            greyNight = backdrop == .frost ? Pair(0x132340, 0x3b5380) : Pair(0x0b1622, 0x2b3b4a)
            glow = isDark ? Pair(0x1c3160, 0xc06a30) : Pair(0x3c62a6, 0xffb070)
            dusk = isDark ? Pair(0x15275c, 0x4a3f78) : Pair(0x2c4a96, 0xa088c0)
        }
    }
}

extension LinearColor {
    func mixed(_ other: LinearColor, _ share: Double) -> LinearColor {
        LinearColor(
            red: red + (other.red - red) * share, green: green + (other.green - green) * share,
            blue: blue + (other.blue - blue) * share)
    }

    var luminance: Double { 0.2126 * red + 0.7152 * green + 0.0722 * blue }

    /// As WCAG counts it.
    func contrast(_ other: LinearColor) -> Double {
        let (one, two) = (luminance + 0.05, other.luminance + 0.05)
        return max(one, two) / min(one, two)
    }
}

// MARK: The picture

extension HourSky {
    /// The sky as a picture, one pixel for a point: it has no edges, and light mixes in linear light
    /// here, which no gradient of the system does. A little noise keeps it from showing steps.
    func picture(_ stage: GraphStage) -> CGImage? {
        let (width, height) = (Int(stage.size.width.rounded(.up)), Int(stage.skyHeight.rounded(.up)))
        guard width > 0, height > 0 else { return nil }
        let falls = (0..<height).map { Float(Self.fall(stage.skyShare(CGFloat($0)))) }
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var noise = Dice(7)
        pixels.withUnsafeMutableBufferPointer { pixels in
            for x in 0..<width {
                let (upper, lower) = column(stage.slot(CGFloat(x)))
                let from = SIMD3(Float(upper.red), Float(upper.green), Float(upper.blue))
                let way = SIMD3(Float(lower.red), Float(lower.green), Float(lower.blue)) - from
                for y in 0..<height {
                    let light = from + way * falls[y]
                    let grain = Float(noise.next()) - 0.5
                    let place = (y * width + x) * 4
                    for part in 0..<3 {
                        let value = light[part]
                        let shown = value <= 0.0031308 ? 12.92 * value : 1.055 * powf(value, 1 / 2.4) - 0.055
                        pixels[place + part] = UInt8(min(max(shown * 255 + grain + 0.5, 0), 255))
                    }
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
