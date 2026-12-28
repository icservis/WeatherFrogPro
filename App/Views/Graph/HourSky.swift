import CoreGraphics
import Foundation
import WeatherFrogKit

/// The sky over the hours of the chart: day, dusk, night and grey weather side by side.
struct HourSky: Sendable, Hashable {
    let backdrop: Backdrop
    private let colors: Colors
    private let place: Coordinate
    private let start: Date
    /// How grey each hour is, from 0 to 1. A missing hour is as grey as the one before it.
    private let cover: [Double]
    /// How grey its day is painted: less where the page's own days are grey already.
    private let grey: [Double]
    /// Half the way the sun moves up and down in a day, as a sine.
    private let swing: Double
    /// Solar noon, in hours after the start.
    private let noon: Double
    /// The sun stays below the horizon.
    let isPolarNight: Bool
    /// The sun rises and sets.
    let hasNight: Bool
    /// Over hours that are moved. All words on that sky stand still, so that no other ink could follow day and night:
    /// its zenith is deeper than the sky under it, at every hour deep enough for white words and a white clock. And day
    /// and night follow each other after the last hour too, where a finger can pull the hours beyond it.
    let isMoving: Bool

    init(
        backdrop: Backdrop, isDark: Bool, place: Coordinate, start: Date, conditions: [Int: WeatherCondition],
        isMoving: Bool = false
    ) {
        self.backdrop = backdrop
        colors = Colors(backdrop, isDark: isDark)
        self.place = place
        self.start = start
        self.isMoving = isMoving

        func hours(_ grey: (WeatherCondition) -> Double) -> [Double] {
            var last = 0.0
            return (0..<GraphStage.hourCount).map { slot in
                last = conditions[slot].map(grey) ?? last
                return last
            }
        }
        cover = hours(Self.grey)
        // A closed cover is as grey as rain, or blue would show between two showers.
        grey = backdrop == .cloud ? hours(Self.greyUnderCloud) : cover.map { min($0 / Self.cloudy, 1) }

        let heights = (0..<144).map { Self.sine(at: start.addingTimeInterval(Double($0) * 600), place) }
        let (high, low) = (heights.max() ?? 1, heights.min() ?? 0)
        // Near the poles the sun hardly moves; its small steps must not look like a whole day.
        swing = max((high - low) / 2, 0.32)
        noon = Double(heights.firstIndex(of: high) ?? 0) / 6
        isPolarNight = high <= 0
        hasNight = high > 0 && low < 0
    }

    private static func sine(at date: Date, _ place: Coordinate) -> Double {
        sin(SunHeight.degrees(at: date, place: place) * .pi / 180) - sin(SunHeight.horizon * .pi / 180)
    }

    private static let cloudy = 0.85

    private static func grey(_ condition: WeatherCondition) -> Double {
        switch condition {
        case .clear, .mostlyClear, .wind, .heat, .cold: 0
        case .partlyCloudy: 0.3
        case .mostlyCloudy: 0.6
        case .cloudy, .fog, .haze, .unknown: cloudy
        case .drizzle: 0.9
        case .rain, .heavyRain, .freezingRain, .sleet, .hail, .lightSnow, .snow, .heavySnow, .thunderstorm,
             .severeStorm: 1
        }
    }

    /// The days of a cloudy page are grey already, and only rain makes them darker.
    private static func greyUnderCloud(_ condition: WeatherCondition) -> Double {
        let grey = grey(condition)
        return grey > cloudy ? grey : 0
    }

    /// Where the sun stands: 0 on the horizon, about 1 at noon, about -1 at midnight.
    func sun(_ slot: Double) -> Double {
        Self.sine(at: start.addingTimeInterval(slot * 3600), place) / swing
    }

    /// The grey of an hour's day.
    func grey(_ slot: Double) -> Double { blurred(grey, at: slot) }

    /// How much of the light the clouds of an hour take, day or night: all of it from a closed cover on.
    private func veil(_ slot: Double) -> Double { min(blurred(cover, at: slot) / Self.cloudy, 1) }

    /// Blurred into its neighbours.
    private func blurred(_ hours: [Double], at slot: Double) -> Double {
        var sum = 0.0, total = 0.0
        for near in Int((slot - 5).rounded(.up))...Int((slot + 5).rounded(.down)) {
            let share = exp(-pow((Double(near) - slot) / 1.9, 2))
            sum += hours[min(max(near, 0), hours.count - 1)] * share
            total += share
        }
        return sum / total
    }

    /// How much of the day there is in the sky, from 0 to 1. Under clouds it is about an hour longer in going.
    private func day(_ slot: Double) -> Double {
        let light = min(max((sun(slot) + 0.42) / (0.8 + 0.24 * veil(slot)), 0), 1)
        return light * light * (3 - 2 * light)
    }

    /// How much of the night lies on the ground as well, from 0 to 1. It comes and goes with that of the sky. Where the
    /// sun does not rise or set there is none, or it would lie on the whole page.
    func shade(_ slot: Double) -> Double { hasNight ? 1 - day(held(slot)) : 0 }

    /// An hour the sky has. Before the first one it stays as it is.
    private func held(_ slot: Double) -> Double {
        min(max(slot, 0), isMoving ? .infinity : Double(GraphStage.hourCount - 1))
    }

    /// How dark the stars find it, from 0 to 1.
    func stars(_ slot: Double) -> Double {
        let sun = sun(slot)
        if isPolarNight, sun > -0.8 { return 0 }
        return min(max((-sun - 0.12) / 0.25, 0), 1) * (1 - veil(slot))
    }

    /// The colours over one hour: at the zenith, at the top of the open sky and at the horizon.
    struct Column: Sendable, Hashable {
        let deep, upper, lower: LinearColor
        fileprivate let isDeep: Bool

        /// - Parameter share: of the way down the open sky. Above that it is less than nothing.
        func light(down share: Double) -> LinearColor {
            let open = upper.mixed(lower, HourSky.fall(share))
            guard isDeep else { return open }
            // A little darker still towards the very top, or that would be a flat wall.
            let top = HourSky.dimming(over: share)
            let zenith = LinearColor(red: deep.red * top, green: deep.green * top, blue: deep.blue * top)
            return open.mixed(zenith, HourSky.depth(share))
        }

        func mixed(_ other: Column, _ share: Double) -> Column {
            Column(
                deep: deep.mixed(other.deep, share), upper: upper.mixed(other.upper, share),
                lower: lower.mixed(other.lower, share), isDeep: isDeep)
        }
    }

    func column(_ slot: Double) -> Column {
        let slot = held(slot)
        let sun = sun(slot)
        let day = day(slot)
        let (grey, veil) = (grey(slot), veil(slot))
        func near(_ height: Double, _ width: Double) -> Double { exp(-pow((sun - height) / width, 2)) }
        let glow = near(0.07, 0.19) * (1 - veil * 0.85)
        let dusk = near(-0.2, 0.22) * (1 - veil * 0.5)
        let away = (slot - noon + 12).truncatingRemainder(dividingBy: 24)
        let polar = isPolarNight ? exp(-pow(((away < 0 ? away + 24 : away) - 12) / 3.4, 2)) * 0.8 : 0

        func mix(_ part: KeyPath<Pair, LinearColor>, glow: Double) -> LinearColor {
            let night = colors.night[keyPath: part].mixed(colors.greyNight[keyPath: part], veil)
            let light = colors.day[keyPath: part]
                .mixed(colors.greyDay[keyPath: part], backdrop == .heat ? grey * 0.2 : grey)
            // Under clouds a dusk has no colour of its own, or it would be a blue bar between two greys.
            return night.mixed(light, day)
                .mixed(colors.dusk[keyPath: part].mixed(night.mixed(light, 0.5), veil), dusk * 0.8)
                .mixed(colors.glow[keyPath: part], glow)
                .mixed(colors.polarNoon[keyPath: part], polar)
        }
        return Column(
            deep: mix(\.deep, glow: glow * 0.22), upper: mix(\.upper, glow: glow * 0.22),
            lower: mix(\.lower, glow: glow * 0.85), isDeep: isMoving)
    }

    /// How much of the lower colour there is at a share of the way down to the horizon.
    static func fall(_ share: Double) -> Double { pow(min(max(share, 0), 1), 1.15) }

    /// How much of the zenith there is: all of it down to under the names, and then less and less.
    static func depth(_ share: Double) -> Double {
        let way = min(max(share / 0.6, 0), 1)
        return 1 - way * way * (3 - 2 * way)
    }

    /// How light the zenith is above the names.
    fileprivate static func dimming(over share: Double) -> Double { 1 - 0.32 * min(max(-share, 0), 1) }

    func light(_ slot: Double, down share: Double) -> LinearColor { column(slot).light(down: share) }

    /// The colours of a shade behind words that neither ink fits: night under white ones, day under dark ones.
    func shade(underWhite isWhite: Bool, down share: Double) -> LinearColor {
        let (upper, lower) = isWhite
            ? (colors.night.upper.mixed(colors.dusk.upper, 0.5), colors.night.lower.mixed(colors.dusk.lower, 0.5))
            : (colors.day.upper, colors.day.lower)
        return upper.mixed(lower, Self.fall(share))
    }

    // MARK: Colours

    private struct Pair: Sendable, Hashable {
        let deep, upper, lower: LinearColor

        /// - Parameter deep: at the zenith, where the upper colour is too light for white words.
        init(deep: UInt32? = nil, _ upper: UInt32, _ lower: UInt32) {
            self.deep = LinearColor(hex: deep ?? upper)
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
            case .heat: isDark ? Pair(deep: 0x8c3c0a, 0xeca23a, 0xffcb74) : Pair(deep: 0x3372a8, 0xffcf7c, 0xfff3cc)
            case .cloud: isDark ? Pair(0x232f3b, 0x4c5a67) : Pair(deep: 0x587089, 0xa3b3c3, 0xdfe3e6)
            // Hours of rain are grey by themselves, and the others are not.
            case .sun, .night, .frost, .rain: isDark
                ? Pair(deep: 0x11488c, 0x1558a6, 0x5a9bcb) : Pair(deep: 0x2470c8, 0x3f96e6, 0xcfe7f5)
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
    /// here, which no gradient of the system does. A little noise keeps it from showing steps. It begins at the edge of
    /// the content: before that the sky stays as it is.
    func picture(_ stage: GraphStage) -> CGImage? {
        let (width, height) = (Int(stage.whole.maxX.rounded(.up)), Int(stage.skyHeight.rounded(.up)))
        guard width > 0, height > 0 else { return nil }
        // What a column is made of at every height, as shares of its three colours.
        let shares = (0..<height).map { SkyShares(stage.skyShare(CGFloat($0)), isDeep: isMoving) }
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var noise = Dice(7)
        pixels.withUnsafeMutableBufferPointer { pixels in
            for x in 0..<width {
                let column = column(stage.slot(CGFloat(x)))
                let (deep, upper, lower) = (column.deep.simd, column.upper.simd, column.lower.simd)
                for y in 0..<height {
                    let share = shares[y]
                    let light = deep * share.deep + upper * share.upper + lower * share.lower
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

extension LinearColor {
    fileprivate var simd: SIMD3<Float> { SIMD3(Float(red), Float(green), Float(blue)) }
}

/// `HourSky.Column.light` for a whole picture: the same at every column, so worked out once for each row.
private struct SkyShares {
    let deep, upper, lower: Float

    init(_ share: Double, isDeep: Bool) {
        let depth = isDeep ? HourSky.depth(share) : 0
        let fall = HourSky.fall(share)
        deep = Float(depth * HourSky.dimming(over: share))
        upper = Float((1 - depth) * (1 - fall))
        lower = Float((1 - depth) * fall)
    }
}
