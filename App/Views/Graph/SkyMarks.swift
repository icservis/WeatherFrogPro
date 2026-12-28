import Accelerate
import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// What stands in the sky of the hours, each over its own: the clouds, the stars, the rain and the snow of the page
/// the chart is opened from. All of it stands still, for the chart is read, and moves with the hours.
///
/// One picture, painted once away from the main thread, over the colours that are there already.
struct SkyMarks: Sendable, Hashable {
    let sky: HourSky
    let stage: GraphStage
    /// Here what falls begins, and is full a little further down: nothing falls through words.
    let clear: CGFloat
    /// The words that are part of the picture. Those over moving hours stand still, with any hour behind them.
    private let words: [CGRect]
    /// The clouds of hours with the blue between them.
    let heaps: [Heap]

    /// A small cloud, far away.
    struct Heap: Sendable, Hashable {
        let frame: CGRect
        /// The hour whose light it has.
        let slot: Double
        let isMirrored: Bool
    }

    init(_ layout: GraphLayout, hours: HourStage? = nil) {
        (sky, stage) = (layout.sky, layout.stage)
        words = stage.isMoving ? [] : ([layout.title, layout.note].compactMap(\.self) + layout.days)
            .filter { !$0.label.text.isEmpty }.map(\.label.frame)
        clear = hours?.clear ?? words.map(\.maxY).max() ?? 0
        heaps = Self.heaps(layout, under: clear)
    }

    /// They stand under the names, clear of the signs and of the line, as large as that leaves them.
    private static func heaps(_ layout: GraphLayout, under clear: CGFloat) -> [Heap] {
        let stage = layout.stage, hours = layout.sky.hours
        var heaps: [Heap] = [], dice = Dice(17), hour = 0
        while hour < hours.count {
            let end = hours[hour...].firstIndex { !$0.hasHeaps } ?? hours.count
            guard end > hour else { hour += 1; continue }
            // Before the first hour is its sky, too.
            let start = hour == 0 ? max(0, stage.x(0) - 240) : stage.x(Double(hour) - 0.5)
            let width = stage.x(Double(end) - 0.5) - start
            let count = max(1, Int(width / 115)), step = width / CGFloat(count)
            for index in 0..<count {
                let middle = start + (CGFloat(index) + 0.35 + 0.3 * dice.next()) * step
                let most = min(116, max(72, step)) * (0.75 + 0.25 * dice.next()), high = dice.next()
                let across = (middle - most / 2)...(middle + most / 2)
                let line = layout.spots.map(\.point).filter { across.contains($0.x) }.map { $0.y - 10 }
                let signs = layout.symbols.map(\.center)
                    .filter { abs($0.x - middle) < (most + GraphLayout.symbolWidth) / 2 }
                    .map { $0.y - GraphLayout.symbolHeight / 2 - 4 }
                let top = clear + 8, room = ((line + signs).min() ?? stage.top) - top
                let height = min(most * 0.68, room)
                let isMirrored = dice.next() < 0.5
                let size = CGSize(width: height / 0.68, height: height)
                // Many short spells would make a row of them.
                guard height > 14, middle - size.width / 2 > (heaps.last?.frame.maxX ?? -.infinity) + 24 else {
                    continue
                }
                heaps.append(Heap(
                    frame: CGRect(
                        origin: CGPoint(x: middle - size.width / 2, y: top + (room - height) * 0.7 * high), size: size),
                    slot: stage.slot(middle), isMirrored: isMirrored))
            }
            hour = end
        }
        return heaps
    }

    /// Pixels for a point. The tiles of what falls have no more than two, and in the largest windows of a Mac the whole
    /// would take more memory than all the skies of a page.
    var scale: CGFloat { min(2, (6_000_000 / max(1, frame.width * frame.height)).squareRoot()) }
    /// So far it goes on beyond the hours, where a finger can pull them.
    private static let beyond: CGFloat = 200
    private static let slope: CGFloat = 80

    var frame: CGRect {
        let more = min(stage.reach, Self.beyond)
        return CGRect(x: -more, y: 0, width: stage.size.width + 2 * more, height: stage.skyHeight).integral
    }

    var picture: SkyPicture {
        SkyPicture(name: "hours \(hashValue)") { paint() }
    }

    // MARK: Where it is

    /// How much of it there is so far to the right. At both ends it goes out.
    private func across(_ part: (Double) -> Double) -> [Double] {
        (0..<Int(frame.width)).map { index in
            let x = frame.minX + CGFloat(index) + 0.5
            let edge = stage.reach > 0 ? min(1, min(x - frame.minX, frame.maxX - x) / Self.slope) : 1
            return Double(edge) * min(1, max(0, part(stage.slot(x))))
        }
    }

    private func down(_ part: (CGFloat) -> Double) -> [Double] {
        (0..<Int(frame.height)).map { min(1, max(0, part(CGFloat($0) + 0.5))) }
    }

    /// The point in which each pixel of a row lies.
    private func points(_ width: Int) -> [Int] {
        (0..<width).map { min(Int(CGFloat($0) / scale), Int(frame.width) - 1) }
    }

    /// Under the names of moving hours it comes slowly, or it would hang from a line. Where the words are part of the
    /// picture, it is there from the top on and leaves only them free.
    private func clearness(_ y: CGFloat) -> Double {
        guard stage.isMoving else { return 1 }
        let way = Double(min(max((y - clear) / HourStage.clearing, 0), 1))
        return way * way * (3 - 2 * way)
    }

    /// Full at an hour that has it, and nothing at one that has not.
    private func share(_ slot: Double, _ has: (HourWeather) -> Bool) -> Double {
        let hours = sky.hours, end = Double(hours.count - 1)
        let place = max(0, slot)
        if place > end { return has(hours[hours.count - 1]) ? max(0, 1 - (place - end) / 4) : 0 }
        let index = min(Int(place), hours.count - 2), way = place - Double(index)
        let next = way * way * (3 - 2 * way)
        return (has(hours[index]) ? 1 - next : 0) + (has(hours[index + 1]) ? next : 0)
    }

    // MARK: Painting

    private func paint() -> CGImage? {
        let size = CGSize(width: frame.width * scale, height: frame.height * scale)
        guard let context = SkyStock.canvas(size) else { return nil }
        cover(context)
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: scale, y: -scale)
        context.interpolationQuality = .high
        stars(in: context)
        clouds(in: context)
        falls(in: context)
        if let mask = SkyCalm(quiet: words, calm: 0, reach: 44).mask(frame.size) {
            context.setBlendMode(.destinationIn)
            context.draw(mask, upright: CGRect(origin: .zero, size: SkyCalm.size(of: mask)))
        }
        return context.makeImage()
    }

    /// Draws something and leaves so much of it.
    private func layer(
        in context: CGContext, across: [Double], down: [Double], _ draw: () -> Void
    ) {
        guard let first = across.firstIndex(where: { $0 > 0 }), let last = across.lastIndex(where: { $0 > 0 }) else {
            return
        }
        context.saveGState()
        context.clip(to: CGRect(x: first, y: 0, width: last - first + 1, height: down.count))
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        draw()
        context.setBlendMode(.destinationIn)
        let whole = CGRect(origin: .zero, size: frame.size)
        if let mask = CGImage.mask(across, isRow: true) { context.draw(mask, in: whole) }
        if let mask = CGImage.mask(down, isRow: false) { context.draw(mask, upright: whole) }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// The relief of the closed covers: their colours are in the sky already, and here comes what is darker or lighter
    /// in them. Behind the names of moving hours, which are white, only what is darker, and nothing behind others.
    private func cover(_ context: CGContext) {
        guard let data = context.data else { return }
        let (width, height) = (context.width, context.height)
        var relief = [Float](repeating: 0, count: width * height)
        var isThere = false
        for kind in [AirRoof.Kind.broken, .cloudy, .heavy] {
            let hours = sky.hours.filter { $0.roof == kind }
            guard let hour = hours.first else { continue }
            isThere = true
            for (isNight, weather) in [(false, hour.day), (true, hour.night)] {
                let shares = across { slot in
                    let night = sky.shade(slot)
                    return sky.share(slot) { $0.roof == kind } * (isNight ? night : 1 - night)
                }
                add(kind, weather, shares: shares.map(Float.init), to: &relief, width: width, height: height)
            }
        }
        guard isThere else { return }
        // How light the sky is under it, for its lights are shares of that: a value for each point.
        let columns = (0..<Int(frame.width)).map { sky.column(stage.slot(frame.minX + CGFloat($0) + 0.5)) }
        let clearness = down(clearness)
        let points = points(width)
        var last = -1
        var lift = [Float](repeating: 0, count: width), row = lift, none: Float = 0, full: Float = 255
        for y in 0..<height {
            let point = min(Int(CGFloat(y) / scale), clearness.count - 1), open = Float(clearness[point])
            if point != last, open > 0 {
                last = point
                let share = stage.skyShare(CGFloat(point))
                let lights = columns.map { column in
                    let light = Float(LinearColor.screen(column.light(down: share).luminance))
                    // On a pale sky white signs would be lost in more light.
                    return 255 * open * max(0, min(1, 2.2 - 4 * light)) * light / max(0.1, 1 - light)
                }
                for x in 0..<width { lift[x] = lights[points[x]] }
            }
            let line = data.advanced(by: y * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            relief.withUnsafeBufferPointer { relief in
                guard let more = relief.baseAddress?.advanced(by: y * width) else { return }
                let count = vDSP_Length(width)
                // What is darker is black, more or less of it.
                var shade: Float = stage.isMoving ? -255 : -255 * open, most: Float = 0.6 * 255
                vDSP_vsmul(more, 1, &shade, &row, 1, count)
                vDSP_vclip(row, 1, &none, &most, &row, 1, count)
                vDSP_vfixu8(row, 1, line + 3, 4, count)
                guard open > 0 else { return }
                vDSP_vmul(more, 1, lift, 1, &row, 1, count)
                vDSP_vclip(row, 1, &none, &full, &row, 1, count)
                for channel in 0..<3 { vDSP_vfixu8(row, 1, line + channel, 4, count) }
                // Only one of the two is more than nothing.
                var dark = [Float](repeating: 0, count: width)
                vDSP_vfltu8(line + 3, 4, &dark, 1, count)
                vDSP_vadd(row, 1, dark, 1, &row, 1, count)
                vDSP_vfixu8(row, 1, line + 3, 4, count)
            }
        }
    }

    /// How much lighter or darker a cover is than all of it at the same height, as a share.
    private func add(
        _ kind: AirRoof.Kind, _ weather: SkyWeather, shares: [Float], to relief: inout [Float], width: Int, height: Int
    ) {
        guard shares.contains(where: { $0 > 0 }),
              let context = SkyStock.canvas(CGSize(width: width, height: height)), let data = context.data
        else { return }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.interpolationQuality = .high
        let lap = 12.0 / 2048
        let lights = AirRoof(weather, AirMood(weather, isDark: sky.isDark), isDark: sky.isDark).lights
        // As high as in the page, so that the clouds are as large.
        let deck = CGSize(width: 2 * frame.height, height: frame.height)
        SkyDrift(
            id: "", picture: .air(kind.rawValue, lights, lap: lap),
            frame: CGRect(x: 0, y: 0, width: deck.width * (1 + lap), height: deck.height),
            period: deck
        ).draw(in: context, size: frame.size, view: CGRect(origin: .zero, size: frame.size))
        let count = vDSP_Length(width), much = points(width).map { shares[$0] * 0.8 }
        var light = [Float](repeating: 0, count: width), part = light
        for y in 0..<height {
            let line = data.advanced(by: y * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            vDSP_vclr(&light, 1, count)
            for (channel, weight) in [Float(0.0722), 0.7152, 0.2126].enumerated() {
                var weight = weight
                vDSP_vfltu8(line + channel, 4, &part, 1, count)
                vDSP_vsma(part, 1, &weight, light, 1, &light, 1, count)
            }
            vDSP_vfltu8(line + 3, 4, &part, 1, count)
            // Where the sky is seen between them it is as it is.
            var sum: Float = 0, cover: Float = 0, toOne: Float = -1 / 255
            vDSP_sve(light, 1, &sum, count)
            vDSP_sve(part, 1, &cover, count)
            var usual = cover > 0 ? cover / 255 / max(1, sum) : 0
            vDSP_vsmsma(light, 1, &usual, part, 1, &toOne, &light, 1, count)
            relief.withUnsafeMutableBufferPointer { relief in
                guard let place = relief.baseAddress?.advanced(by: y * width) else { return }
                vDSP_vma(light, 1, much, 1, place, 1, place, 1, count)
            }
        }
    }

    private func stars(in context: CGContext) {
        // Behind the names a little dimmer.
        let down = down { y in 0.55 + 0.45 * clearness(y) }
        layer(in: context, across: across(sky.stars), down: down) {
            for (index, picture) in ([AirStars.band] + AirStars.all.map(\.picture)).enumerated() {
                SkyDrift(id: "\(index)", picture: picture, frame: CGRect(origin: .zero, size: AirStars.size))
                    .draw(in: context, size: frame.size, view: CGRect(origin: .zero, size: frame.size))
            }
        }
    }

    private func clouds(in context: CGContext) {
        for heap in heaps {
            let hour = sky.hours[min(max(Int(heap.slot.rounded()), 0), sky.hours.count - 1)]
            let night = sky.shade(heap.slot)
            for (weather, share) in [(hour.day, 1 - night), (hour.night, night)] where share > 0 {
                let tones = AirFairTones(AirMood(weather, isDark: sky.isDark), low: 0), asset = "SkyAirCumulusSmall"
                // With their burning edges, where those are apart.
                for picture in [SkyPicture.air(asset, tones.near), tones.silver.map { .airSilver(asset, $0) }] {
                    guard let image = picture?.paint() else { continue }
                    context.saveGState()
                    context.setAlpha(share)
                    context.draw(
                        image, upright: heap.frame.offsetBy(dx: -frame.minX, dy: 0), isMirrored: heap.isMirrored)
                    context.restoreGState()
                }
            }
        }
    }

    private func falls(in context: CGContext) {
        let down = down(clearness)
        var known: Set<SkyWeather> = []
        for hour in sky.hours where hour.day.fall != .none {
            let (fall, strength) = (hour.day.fall, hour.day.strength)
            var one = SkyWeather()
            (one.fall, one.strength) = (fall, strength)
            guard known.insert(one).inserted else { continue }
            let shares = across { slot in share(slot) { $0.day.fall == fall && $0.day.strength == strength } }
            layer(in: context, across: shares, down: down) {
                for (drift, size) in Self.drifts(fall, strength) {
                    var far = drift
                    far.frame = CGRect(
                        x: -90 * size, y: -170 * size, width: drift.frame.width * size,
                        height: drift.frame.height * size)
                    far.draw(in: context, size: frame.size, view: CGRect(origin: .zero, size: frame.size))
                }
            }
        }
    }

    /// The fields of what falls, and how large they are. It falls farther away than on a page, smaller and closer, or
    /// a few hours would have a handful of drops; and nothing falls right before the eye.
    private static func drifts(_ fall: SkyWeather.Fall, _ strength: Double) -> [(SkyDrift, CGFloat)] {
        let wind = -0.35
        func rain(_ strength: Double) -> [(SkyDrift, CGFloat)] {
            let drops = AirRain.drifts(strength: strength, wind: wind, depths: strength <= 0.25 ? 3 : 2)
            return [(drops[0], 0.8)] + [0.5, 0.6, 0.72].map { (drops[1], $0) }
        }
        switch fall {
        case .none: return []
        case .rain: return rain(strength)
        case .sleet:
            return rain(max(0.3, strength * 0.6)).prefix(3)
                + AirSnow.wet(strength: strength, wind: wind).map { ($0, 0.6) }
        case .hail:
            return rain(max(0.3, strength * 0.6)).prefix(2)
                + AirHail.drifts(strength: strength, wind: wind).prefix(2).map { ($0, 0.6) }
        case .snow:
            let flakes = AirSnow.drifts(strength: strength, wind: wind)
            return [(flakes[0], 0.8), (flakes[1], 0.55), (flakes[1], 0.75), (flakes[2], 0.5)]
        }
    }
}

extension HourWeather {
    fileprivate var hasHeaps: Bool { (.few ... .some).contains(day.cover) && day.fall == .none && !day.isFogged }

    /// The closed or broken cover it has, if any.
    fileprivate var roof: AirRoof.Kind? {
        guard day.cover > .some || day.fall != .none, !day.isFogged else { return nil }
        return AirRoof(day, AirMood(day, isDark: true), isDark: true).kind
    }
}

extension CGImage {
    /// More or less of a layer, from the left to the right or from the top down.
    fileprivate static func mask(_ parts: [Double], isRow: Bool) -> CGImage? {
        let size = isRow ? CGSize(width: parts.count, height: 1) : CGSize(width: 1, height: parts.count)
        guard let context = SkyStock.canvas(size), let data = context.data else { return nil }
        for (index, part) in parts.enumerated() {
            let pixel = data.advanced(by: isRow ? index * 4 : index * context.bytesPerRow)
                .assumingMemoryBound(to: UInt8.self)
            for channel in 0..<4 { pixel[channel] = UInt8((part * 255).rounded()) }
        }
        return context.makeImage()
    }
}

/// The picture of it over the strip. Until it is painted only the colours of the sky are there, or what stood there
/// for the weather before.
struct SkyMarksView: View {
    let marks: SkyMarks

    @State private var painted: (frame: CGRect, image: CGImage)?

    var body: some View {
        let picture = marks.picture
        let ready = SkyStock.shared.ready(picture)
        let image = ready ?? painted.flatMap { $0.frame == marks.frame ? $0.image : nil }
        ZStack {
            if let image { Image(decorative: image, scale: marks.scale) }
        }
        .frame(width: marks.frame.width, height: marks.frame.height)
        .task(id: picture.name) {
            guard let image = await SkyStock.shared.imageAtRest(picture), !Task.isCancelled else { return }
            withAnimation(ready == nil ? .easeOut(duration: 0.3) : nil) { painted = (marks.frame, image) }
        }
    }
}
