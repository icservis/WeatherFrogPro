import SwiftUI
import WeatherFrogKit

/// The sky over the whole window. It stands still when the page moves aside, and goes on behind the places and under
/// the sheet, where it can be seen beside round corners.
struct WideSky: View {
    /// `nil` while none is known. Then there are only calm colours.
    let weather: SkyWeather?
    /// Another one for each sky that comes after none.
    let count: Int
    let calm: [SkyField]
    let isDark: Bool
    let stage: WideStage
    let room: WideSkyRoom
    /// Words, signs and buttons, where they are now, and the large number.
    let small: [CGRect]
    let number: CGRect
    /// The parts of the number.
    let figures: [CGRect]
    let isUnderChart: Bool
    let isCovered: Bool

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let air = weather.map { WideAir($0, in: room, isDark: isDark) }
        let colors = WideColors(
            fields: air?.sky.fields ?? calm, light: WideLight(stage, isMirrored: room.isMirrored),
            cover: weather.flatMap { WideColors.cover($0, isDark: isDark) }, isUnderChart: isUnderChart)
        let gone = colors.aside.map { [$0] } ?? []
        ZStack(alignment: .topLeading) {
            WideGround(colors: colors)
                .recolors()
            // Each is a view of its own. One that is still going would come back, with the clouds of the place before.
            ForEach(air == nil ? [] : [count], id: \.self) { _ in
                if let air { clouds(air, colors, gone) }
            }
            .transition(.opacity)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func clouds(_ air: WideAir, _ colors: WideColors, _ gone: [CGRect]) -> some View {
        ZStack {
            let veils = air.veils(
                small: small, number: number, figures: figures, hasMoreContrast: contrast == .increased,
                gone: gone)
            ForEach(veils) { veil in
                SkyLayers(
                    drifts: veil.drifts, isCovered: isCovered, quiet: veil.quiet, calm: veil.calm,
                    reach: veil.reach, gone: veil.gone)
                    .lies(at: veil.id)
            }
            if !air.sky.before.isEmpty, !stage.isPushed {
                SkyLayers(drifts: air.sky.before, isCovered: isCovered, gone: gone)
                    .lies(at: .before)
            }
        }
        .recolors()
        // Beside the places what falls can be seen down to the foot.
        .frame(
            width: stage.size.width,
            height: colors.aside == nil ? min(stage.height, room.rim + 60) : stage.height)
    }
}

/// The light behind the clouds.
private struct WideGround: View {
    let colors: WideColors

    private static let columns = 13
    private static let near = 9
    private static let far = 3
    private static let rows = near + far

    var body: some View {
        let points = points, size = colors.light.size
        MeshGradient(
            width: Self.columns, height: Self.rows, points: points,
            colors: points.map { Color(colors.light(x: CGFloat($0.x) * size.width, y: CGFloat($0.y) * size.height)) },
            smoothsColors: true, colorSpace: .device)
    }

    /// Close to each other down to the rim, where the colours change, and farther apart below it.
    private var points: [SIMD2<Float>] {
        let light = colors.light
        let end = min(1, light.depth / light.size.height)
        let heights = (0..<Self.near).map { end * Double($0) / Double(Self.near - 1) }
            + (1...Self.far).map { end + (1 - end) * Double($0) / Double(Self.far) }
        return heights.flatMap { height in
            (0..<Self.columns).map { SIMD2(Float($0) / Float(Self.columns - 1), Float(height)) }
        }
    }
}

/// The colours of the window's sky, and where there is nothing else: behind the places, whose words stand there down
/// to the foot, the clouds end above the land.
struct WideColors: Sendable, Hashable {
    /// The open sky.
    let fields: [SkyField]
    let light: WideLight
    /// The colours of a sky that is closed, with its clouds. They stand in for those where the clouds end.
    var cover: SkyTones?
    /// The chart lets the sky through at its edge, and reckons with these colours alone.
    var isUnderChart = false

    /// Of a sky without a cover the open one is all there is.
    static func cover(_ weather: SkyWeather, isDark: Bool) -> SkyTones? {
        weather.cover > .some || weather.isFogged ? SkyTones(weather, isDark: isDark) : nil
    }

    /// Without clouds, on the screen.
    var aside: CGRect? {
        guard light.list > 0 else { return nil }
        let top = isUnderChart ? 0 : light.depth * 0.8
        let width = light.list + WideStage.placesGap + (isUnderChart ? 90 : 0)
        return CGRect(
            x: light.isMirrored ? light.size.width - width : 0, y: top, width: width, height: light.size.height - top)
    }
    static let reach: CGFloat = 60

    func light(x: CGFloat, y: CGFloat) -> LinearColor {
        let place = light.place(x: x, y: y)
        let open = SkyField.light(of: fields, x: place.x, y: place.y)
        guard let cover, let aside else { return open }
        let distance = hypot(max(aside.minX - x, 0, x - aside.maxX), max(aside.minY - y, 0, y - aside.maxY))
        let share = 1 - min(1, distance / Self.reach)
        guard share > 0 else { return open }
        // Words can be read in the upper three quarters of a sky.
        let closed = cover.light(down: min(1, place.y) * 0.75)
        return open.covered(by: closed, share)
    }
}

/// Drops that burst on the upper edge of a wide sheet.
struct WideSplashes: View {
    let weather: SkyWeather
    let width: CGFloat
    let isCovered: Bool

    /// The edge lies so far below the top of this view.
    static let edge: CGFloat = height - 4
    private static let height: CGFloat = 40
    private static let tile: CGFloat = 360

    var body: some View {
        ZStack {
            if weather.fall == .rain || weather.fall == .hail {
                SkyLayers(drifts: drifts, isCovered: isCovered)
                    .frame(width: width, height: Self.height)
            }
        }
        .recolors()
    }

    /// Two groups in turn along the edge, each with its own time. The tiles are never cut, for between their drops and
    /// their sides is room, and a wider edge only draws them apart.
    private var drifts: [SkyDrift] {
        let count = max(1, Int(width / Self.tile)), step = width / CGFloat(count)
        return (0..<min(2, count)).flatMap { half in
            AirSplashes.drifts(weather, width: Self.tile, seed: half * 10).map { splash in
                var drift = splash
                drift.id += " \(half)"
                drift.frame.origin.x = CGFloat(half) * step
                if count > 2 {
                    drift.repeats = .across
                    drift.period = CGSize(width: 2 * step, height: 0)
                }
                drift.pulse = splash.pulse.map { pulse in
                    var pulse = pulse
                    pulse.period *= 1 + 0.23 * Double(half)
                    return pulse
                }
                return drift
            }
        }
    }
}

/// Where a point of the window lies in the sky's own measure. Over the page it is as on a phone: the last light stands
/// on the rim. Behind the places the day goes on down to the foot of the window.
struct WideLight: Sendable, Hashable {
    let size: CGSize
    /// The list, the page's beginning in the window and the page's width.
    let list, origin, sheet: CGFloat
    /// Where the sky ends for the page. Under a low rim it is not pushed together.
    let depth: CGFloat
    let isMirrored: Bool

    init(_ stage: WideStage, isMirrored: Bool) {
        size = stage.size
        list = stage.hasPlacesOpen || stage.isPushed ? stage.placesWidth : 0
        origin = stage.origin
        sheet = stage.sheetWidth
        depth = max(stage.rim, 262)
        self.isMirrored = isMirrored
    }

    /// 0 to 1 across the page and from the top down to the rim, as `SkyField` counts.
    func place(x: Double, y: Double) -> (x: Double, y: Double) {
        let lead = isMirrored ? size.width - x : x
        let down = y / depth
        let near = down > 1 ? 1 + (down - 1) * 0.12 : down
        let far = min(near, y / size.height)
        return ((isMirrored ? x : x - origin) / sheet, far + (near - far) * nearness(lead))
    }

    /// From 0 behind the list to 1 over the page.
    private func nearness(_ x: Double) -> Double {
        guard list > 0 else { return 1 }
        let start = list * 0.55
        let share = min(1, max(0, (x - start) / (list + WideStage.placesGap + 64 - start)))
        return share * share * (3 - 2 * share)
    }
}
