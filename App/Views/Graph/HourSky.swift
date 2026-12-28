import CoreGraphics
import Foundation
import WeatherFrogKit

/// The sky over the hours of the chart: that of each hour's own weather, as the page of the place paints it, side by
/// side from day through dusk into night.
struct HourSky: Sendable, Hashable {
    let backdrop: Backdrop
    /// The skies there are, and which of them each hour has. A missing hour has that of the one before it.
    private let skies: [Sky]
    private let kinds: [Int]
    /// The weather of each hour, likewise.
    let hours: [HourWeather]
    /// The hours from which one takes most of its colours: see `loans`.
    private let loans: [ClosedRange<Int>?]
    /// How much of its light clouds, fog, rain or snow take from each hour, from 0 to 1.
    private let cover: [Double]
    let isDark: Bool
    private let place: Coordinate
    private let start: Date
    /// How much of the day the page of the place shows now: all of it or none.
    private let dayNow: Double?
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

    /// - Parameters:
    ///   - hours: the weather of each hour that is known, counted from the first.
    ///   - isDayNow: whether the page the chart is opened from shows a day, if the first hour is the running one.
    init(
        backdrop: Backdrop, isDark: Bool, place: Coordinate, start: Date, hours: [Int: HourWeather],
        isDayNow: Bool? = nil, isMoving: Bool = false
    ) {
        self.backdrop = backdrop
        self.isDark = isDark
        self.place = place
        self.start = start
        self.isMoving = isMoving
        dayNow = isDayNow.map { $0 ? 1 : 0 }

        let heights = (0..<144).map { Self.sine(at: start.addingTimeInterval(Double($0) * 600), place) }
        let (high, low) = (heights.max() ?? 1, heights.min() ?? 0)
        // Near the poles the sun hardly moves; its small steps must not look like a whole day.
        swing = max((high - low) / 2, 0.32)
        noon = Double(heights.firstIndex(of: high) ?? 0) / 6
        isPolarNight = high <= 0
        let hasNight = high > 0 && low < 0
        self.hasNight = hasNight

        var skies: [Sky] = [], known: [HourWeather: Int] = [:]
        var last = hours.min { $0.key < $1.key }?.value
            ?? HourWeather(day: SkyWeather(sunHeight: 40), night: SkyWeather(backdrop: .night, sunHeight: -30))
        let all = (0..<GraphStage.hourCount).map { slot in
            last = hours[slot] ?? last
            return last
        }
        self.hours = all
        kinds = all.map { hour in
            if let kind = known[hour] { return kind }
            known[hour] = skies.count
            skies.append(Sky(hour, isDark: isDark, hasNight: hasNight, isMoving: isMoving))
            return skies.count - 1
        }
        self.skies = skies
        loans = Self.loans(kinds.map { skies[$0].brightness })
        cover = all.map(\.cover)
    }

    private static func sine(at date: Date, _ place: Coordinate) -> Double {
        sin(SunHeight.degrees(at: date, place: place) * .pi / 180) - sin(SunHeight.horizon * .pi / 180)
    }

    /// Where the sun stands: 0 on the horizon, about 1 at noon, about -1 at midnight.
    func sun(_ slot: Double) -> Double {
        Self.sine(at: start.addingTimeInterval(slot * 3600), place) / swing
    }

    /// How much of the light the clouds of an hour take, day or night.
    func veil(_ slot: Double) -> Double { near(slot).reduce(0) { $0 + cover[$1.hour] * $1.share } }

    /// How much there is in the sky of a kind of weather, from 0 to 1.
    func share(_ slot: Double, _ has: (HourWeather) -> Bool) -> Double {
        near(slot).reduce(0) { $0 + (has(hours[$1.hour]) ? $1.share : 0) }
    }

    /// The hours that are seen in the sky of one, each blurred into its neighbours. Together they are one. Before the
    /// first one there is only its own sky, that of the page the chart is opened from, and after it the blur grows.
    private func near(_ slot: Double) -> [(hour: Int, share: Double)] {
        let width = 1.2 + min(max(slot, 0) / 3, 1)
        let slot = max(slot, -3)
        let hours = (Int((slot - 6).rounded(.up))...Int((slot + 6).rounded(.down)))
            .map { (hour: min(max($0, 0), kinds.count - 1), share: exp(-pow((Double($0) - slot) / width, 2))) }
        let total = hours.reduce(0) { $0 + $1.share }
        return hours.map { ($0.hour, $0.share / total) }
    }

    /// How much of the day there is in the sky, from 0 to 1. Under clouds it is about an hour longer in going.
    private func day(_ slot: Double) -> Double {
        let light = min(max((sun(slot) + 0.42) / (0.8 + 0.24 * veil(slot)), 0), 1)
        let day = light * light * (3 - 2 * light)
        // The page has no hour between the two, and the chart begins with its sky.
        guard let dayNow, hasNight else { return day }
        let way = min(max(slot / 2.5, 0), 1)
        return dayNow + (day - dayNow) * way * way * (3 - 2 * way)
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
        let sun = sun(held(slot))
        return min(max((-sun - (isPolarNight ? 0.7 : 0.12)) / 0.25, 0), 1) * (1 - veil(slot))
    }

    /// The colours over one hour: at the zenith, and evenly spread from the top of the open sky to the horizon.
    struct Column: Sendable, Hashable {
        fileprivate(set) var deep: LinearColor
        fileprivate(set) var open: [LinearColor]
        fileprivate let isDeep: Bool

        /// - Parameter share: of the way down the open sky. Above that it is less than nothing.
        func light(down share: Double) -> LinearColor {
            let row = SkyRow(share, count: open.count, isDeep: isDeep)
            let light = open[row.index].mixed(open[row.index + 1], row.next)
            // A little darker still towards the very top, or that would be a flat wall.
            return light.mixed(deep.mixed(.black, 1 - row.dimming), row.depth)
        }

        func mixed(_ other: Column, _ share: Double) -> Column {
            Column(
                deep: deep.mixed(other.deep, share), open: zip(open, other.open).map { $0.mixed($1, share) },
                isDeep: isDeep)
        }

        /// With so much of a light that comes from the horizon, and a little of it up to the top.
        fileprivate mutating func lay(_ pair: Pair, top: Double, foot: Double) {
            deep = deep.mixed(pair.deep, top)
            for index in open.indices {
                let down = Double(index) / Double(open.count - 1)
                open[index] = open[index].mixed(pair.upper.mixed(pair.lower, down), top + (foot - top) * down)
            }
        }
    }

    func column(_ slot: Double) -> Column {
        let near = near(slot)
        let slot = held(slot)
        let sun = sun(slot)
        let day = day(slot)
        let veil = near.reduce(0) { $0 + cover[$1.hour] * $1.share }
        func bell(_ height: Double, _ width: Double) -> Double { exp(-pow((sun - height) / width, 2)) }
        // Under clouds a dusk has no colour of its own, or it would be a blue bar between two greys.
        let glow = bell(0.07, 0.19) * (1 - veil * 0.85)
        let dusk = bell(-0.2, 0.22) * (1 - veil)
        let away = (slot - noon + 12).truncatingRemainder(dividingBy: 24)
        let polar = isPolarNight ? exp(-pow(((away < 0 ? away + 24 : away) - 12) / 3.4, 2)) * 0.8 : 0

        var shares: [Int: Double] = [:]
        for (hour, share) in near {
            guard let loan = loans[hour] else {
                shares[kinds[hour], default: 0] += share
                continue
            }
            shares[kinds[hour], default: 0] += share * (1 - Self.lent)
            for side in [loan.lowerBound, loan.upperBound] { shares[kinds[side], default: 0] += share * Self.lent / 2 }
        }
        var column: Column?, total = 0.0
        // In the order of the hours, so that the same hour always has the same sky to the last digit.
        for (kind, share) in shares.sorted(by: { $0.key < $1.key }) {
            let sky = skies[kind].night.mixed(skies[kind].day, day)
            total += share
            column = column?.mixed(sky, share / total) ?? sky
        }
        var light = column ?? skies[0].day
        let low = isDark ? Low.dark : Low.light
        light.lay(low.dusk, top: dusk * 0.8, foot: dusk * 0.8)
        light.lay(low.glow, top: glow * 0.22, foot: glow * 0.85)
        light.lay(low.polarNoon, top: polar * (1 - 0.6 * veil), foot: polar * (1 - 0.6 * veil))
        return Column(deep: light.deep, open: light.open, isDeep: isMoving)
    }

    /// How much of the zenith there is: all of it down to under the names, and then less and less.
    static func depth(_ share: Double) -> Double {
        let way = min(max(share / 0.6, 0), 1)
        return 1 - way * way * (3 - 2 * way)
    }

    /// How light the zenith is above the names.
    fileprivate static func dimming(over share: Double) -> Double { 1 - 0.32 * min(max(-share, 0), 1) }

    func light(_ slot: Double, down share: Double) -> LinearColor { column(slot).light(down: share) }

    /// The colour of a shade behind words that neither ink fits: the first hour's night under white ones, a pale day
    /// under dark ones.
    func shade(underWhite isWhite: Bool) -> LinearColor {
        isWhite ? skies[kinds[0]].night.deep.deep(under: 0.03, isFuller: false) : LinearColor(hex: 0xcfe7f5)
    }

    /// So much of its colours a short bright spell takes from the hours around it.
    private static let lent = 0.8

    /// A dry hour or two between dark ones would stand there as a light stripe, which nobody sees in a sky. They take
    /// most of their colours from the hours on both sides. What they are is still said by their signs.
    static func loans(_ lights: [Double]) -> [ClosedRange<Int>?] {
        let longest = 3
        return lights.indices.map { hour in
            // The first and the last weather goes on beyond the hours.
            guard let before = lights[..<hour].lastIndex(where: { $0 < lights[hour] * 0.9 }),
                  let after = lights[hour...].firstIndex(where: { $0 < lights[hour] * 0.9 }),
                  after - before - 1 <= longest else { return nil }
            return before...after
        }
    }

    // MARK: Colours

    /// One weather by day and by night.
    private struct Sky: Sendable, Hashable {
        let day, night: Column
        /// Of the open sky by day.
        var brightness: Double { day.open.reduce(0) { $0 + $1.luminance } / Double(day.open.count) }

        init(_ hour: HourWeather, isDark: Bool, hasNight: Bool, isMoving: Bool) {
            func column(_ weather: SkyWeather, light: Double, deepest: Double) -> Column {
                let open = SkyTones(weather, isDark: isDark).stops.map { stop in
                    let stop = stop.dimmed(light), bright = stop.luminance
                    // Over moving hours the signs are white: the palest cover or fog is a little less pale for them.
                    return isMoving && bright > 0.5 && weather.backdrop != .heat
                        ? stop.mixed(.black, 1 - (0.5 + (bright - 0.5) * 0.4) / bright) : stop
                }
                // Darker gold would be mud.
                let isBlue = weather.sunHeight > 0 || weather.fall == .none && weather.backdrop == .frost
                let deep = weather.backdrop == .heat
                    ? LinearColor(hex: isDark ? 0x8c3c0a : 0xb85409) : open[1].deep(under: deepest, isFuller: isBlue)
                return Column(deep: deep, open: open, isDeep: false)
            }
            day = column(hour.day, light: 1, deepest: HourSky.deepest)
            // The page of a place has one sky for frost and for all that falls, day and night. Here one stands beside
            // the other.
            let isSame = hour.night.fall != .none || hour.night.backdrop == .frost
            night = column(hour.night, light: isSame && hasNight ? 0.62 : 1, deepest: hasNight ? 0.014 : 0.05)
        }
    }

    /// White words get five to one from it.
    private static let deepest = 0.16

    fileprivate struct Pair: Sendable, Hashable {
        let deep, upper, lower: LinearColor

        init(_ upper: UInt32, _ lower: UInt32) {
            self.upper = LinearColor(hex: upper)
            self.lower = LinearColor(hex: lower)
            deep = self.upper
        }
    }

    /// The light of a low sun, of the time after it, and of a noon without one. No page has it: one hour there has one
    /// sky, and here it goes from one into the other.
    private struct Low: Sendable {
        let glow, dusk: Pair
        let polarNoon = Pair(0x1d3a68, 0x7d83b4)

        static let light = Low(glow: Pair(0x3c62a6, 0xffb070), dusk: Pair(0x2c4a96, 0xa088c0))
        static let dark = Low(glow: Pair(0x1c3160, 0xc06a30), dusk: Pair(0x15275c, 0x4a3f78))
    }
}

/// The weather of an hour under the sky of the day and under that of the night. Hours that look alike are the same.
struct HourWeather: Sendable, Hashable {
    let day, night: SkyWeather

    init(day: SkyWeather, night: SkyWeather) {
        (self.day, self.night) = (day, night)
    }

    /// - Parameter known: what the page of the place shows for this hour, if it is the running one.
    init(_ hour: HourForecast, place: Coordinate, format: WeatherFormat, known: SkyWeather? = nil) {
        var sky = known ?? SkyWeather(hour, at: hour.date, place: place, format: format)
        // Wind and the place of the sun have no colour, and of the rest only what can be seen.
        (sky.wind, sky.sunSide) = (0, 0)
        sky.cloud = [0, 0.4, 0.4, 0.8, 1][sky.cover.rawValue]
        sky.strength = sky.strength <= 0.25 ? min(sky.strength, 0.2) : max(0.3, (sky.strength * 10).rounded() / 10)
        sky.fog = !sky.isFogged ? min(0.4, (sky.fog * 10).rounded() / 10) : max(0.5, (sky.fog * 10).rounded() / 10)
        func under(isDaylight: Bool) -> SkyWeather {
            var sky = sky
            sky.backdrop = Backdrop(
                condition: hour.condition, temperature: hour.temperature, isDaylight: isDaylight)
            sky.sunHeight = isDaylight ? 40 : -30
            return sky
        }
        (day, night) = (under(isDaylight: true), under(isDaylight: false))
    }

    /// How much of the light of sun and stars is taken.
    fileprivate var cover: Double {
        day.fall != .none || day.isFogged ? 1 : min(day.cloud / 0.9, 1)
    }
}

extension LinearColor {
    /// As the sky gets towards the zenith: no lighter than that. Where it is blue its colour gets fuller on the way, or
    /// it would turn to steel.
    fileprivate func deep(under most: Double, isFuller: Bool) -> LinearColor {
        var color = self
        let brightest = max(red, green, blue, 1e-6)
        for step in 1...6 where isFuller && color.luminance > most {
            func full(_ part: Double) -> Double { brightest * pow(part / brightest, 1 + Double(step) / 10) }
            color = LinearColor(red: full(red), green: full(green), blue: full(blue))
        }
        return color.luminance > most ? color.mixed(.black, 1 - most / color.luminance) : color
    }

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
    /// The sky as a picture: it has no edges, and light mixes in linear light here, which no gradient of the system
    /// does. A little noise keeps it from showing steps. It begins at the edge of the content: before that the sky
    /// stays as it is.
    /// - Parameter step: points for a pixel.
    func picture(_ stage: GraphStage, step: Int = 1) -> CGImage? {
        func pixels(_ length: CGFloat) -> Int { Int((length / CGFloat(step)).rounded(.up)) }
        func middle(_ pixel: Int) -> CGFloat { CGFloat(pixel * step) + CGFloat(step - 1) / 2 }
        let (width, height) = (pixels(stage.whole.maxX), pixels(stage.skyHeight))
        guard width > 0, height > 0 else { return nil }
        // What a column is made of at every height.
        let rows = (0..<height).map {
            SkyRow(stage.skyShare(middle($0)), count: skies[0].day.open.count, isDeep: isMoving)
        }
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var noise = Dice(7)
        pixels.withUnsafeMutableBufferPointer { pixels in
            for x in 0..<width {
                let column = column(stage.slot(middle(x)))
                let (deep, open) = (column.deep.simd, column.open.map(\.simd))
                for y in 0..<height {
                    let row = rows[y], (next, depth) = (Float(row.next), Float(row.depth))
                    let sky = open[row.index] * (1 - next) + open[row.index + 1] * next
                    let light = deep * (Float(row.dimming) * depth) + sky * (1 - depth)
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

/// What of a column is seen at one height: between which two of its colours, and how much of the zenith.
private struct SkyRow {
    let index: Int
    let next, depth, dimming: Double

    init(_ share: Double, count: Int, isDeep: Bool) {
        let place = min(max(share, 0), 1) * Double(count - 1)
        index = min(count - 2, Int(place))
        next = place - Double(index)
        depth = isDeep ? HourSky.depth(share) : 0
        dimming = HourSky.dimming(over: share)
    }
}
