import CoreGraphics
import Foundation
import WeatherFrogKit

/// Stars, rain and snow, each over its own hours. They stand still: the chart is read, not watched.
struct SkyMarks: Sendable, Hashable {
    struct Dot: Sendable, Hashable {
        let center: CGPoint
        let radius: CGFloat
        let light: Double
    }

    struct Drop: Sendable, Hashable {
        let from: CGPoint
        let length: CGFloat
        let light: Double

        static let slant: CGFloat = 0.24
        var to: CGPoint { CGPoint(x: from.x - length * Self.slant, y: from.y + length) }
    }

    private(set) var dots: [Dot] = []
    private(set) var drops: [Drop] = []

    /// - Parameter hours: the stage of moving hours, whose words stand still. There rain begins under the days and is
    ///   full a little further down. The stars go up to the top, a little dimmer behind the words.
    init(_ layout: GraphLayout, hours: HourStage? = nil) {
        if let hours {
            fall(over: layout, hours)
        } else {
            fall(over: layout)
        }
    }

    private mutating func fall(over layout: GraphLayout, _ hours: HourStage) {
        let (stage, sky) = (layout.stage, layout.sky)
        var dice = Dice(11)
        let (width, height) = (stage.size.width, stage.low + 60)
        for _ in 0..<Int(190 * width * height / 228_988) {
            let x = dice.next() * width
            let y = pow(dice.next(), 1.2) * (stage.low - 20) + 4
            let slot = max(stage.slot(x), 0)
            let light = sky.stars(slot) * (0.35 + dice.next() * 0.6) * (0.65 + 0.35 * hours.clearness(y))
            let radius = dice.next() < 0.12 ? 1.1 : 0.5 + dice.next() * 0.25
            if light >= 0.05 { dots.append(Dot(center: CGPoint(x: x, y: y), radius: radius, light: light)) }
        }
        // The same stars go on where the hours are pulled beyond their ends.
        for _ in 0..<Int(190 * 2 * stage.reach * height / 228_988) {
            let place = dice.next() * 2 * stage.reach
            let x = place < stage.reach ? -place : width + place - stage.reach
            let y = pow(dice.next(), 1.2) * (stage.low - 20) + 4
            let slot = max(stage.slot(x), 0)
            let light = sky.stars(slot) * (0.35 + dice.next() * 0.6) * (0.65 + 0.35 * hours.clearness(y))
            if light >= 0.05 { dots.append(Dot(center: CGPoint(x: x, y: y), radius: 0.6, light: light)) }
        }
        let end = layout.spots.last?.slot
        for spot in layout.spots where spot.hour.precipitationAmount > 0 && spot.hour.precipitationAmount.isFinite {
            // The first hour rains on everything before it as well, but thinner. After the last one it stops softly.
            let (isFirst, isLast) = (spot.slot == 0, spot.slot == end)
            let half = stage.hourWidth / 2
            let from = isFirst ? -stage.reach : spot.point.x - half
            let across = isFirst ? stage.reach + stage.first + half : isLast ? 60 : stage.hourWidth
            let room = across / 7.5 * (isFirst ? 0.5 : 1) * height / 262 * 0.7
            let isSnow = Falling(spot.hour.condition) == .snow
            // A cloudburst of fifty millimetres would be a wall.
            for _ in 0..<Int(((3 + min(spot.hour.precipitationAmount, 12) * 4) * room).rounded()) {
                let x = from + dice.next() * across
                let y = dice.next() * (layout.line.y(at: x) - 14)
                let light = (0.22 + dice.next() * 0.4) * (isLast ? Double(1 - (x - from) / across) : 1)
                if isSnow {
                    let dot = Dot(
                        center: CGPoint(x: x, y: y), radius: 0.7 + dice.next() * 1.3,
                        light: (light + 0.15) * hours.clearness(y))
                    if dot.light > 0.02 { dots.append(dot) }
                } else {
                    let length = 9 + dice.next() * 15
                    let drop = Drop(
                        from: CGPoint(x: x, y: y), length: length, light: light * hours.clearness(y + length / 2))
                    if drop.light > 0.02 { drops.append(drop) }
                }
            }
        }
    }

    private mutating func fall(over layout: GraphLayout) {
        let (stage, sky) = (layout.stage, layout.sky)
        // Nothing falls through the names.
        let words = ([layout.title, layout.note].compactMap(\.self) + layout.days).filter { !$0.label.text.isEmpty }
            .map { $0.label.frame.insetBy(dx: -10, dy: 0) }
        func isWord(_ x: CGFloat, _ y: CGFloat) -> Bool {
            words.contains { $0.minX < x && x < $0.maxX && $0.minY - 14 < y && y < $0.maxY + 2 }
        }
        var dice = Dice(11)
        let width = stage.size.width
        let depth = stage.low - 20

        for _ in 0..<Int(190 * width * stage.low / 183_500) {
            let x = dice.next() * width
            let y = pow(dice.next(), 1.4) * depth + 4
            let slot = min(max(stage.slot(x), 0), Double(GraphStage.hourCount - 1))
            let light = sky.stars(slot) * (0.35 + dice.next() * 0.6)
            let radius = dice.next() < 0.12 ? 1.1 : 0.5 + dice.next() * 0.25
            guard light >= 0.05, !isWord(x, y) else { continue }
            dots.append(Dot(center: CGPoint(x: x, y: y), radius: radius, light: light))
        }

        for spot in layout.spots where spot.hour.precipitationAmount > 0 && spot.hour.precipitationAmount.isFinite {
            // The first hour rains on everything before it as well, but thinner where little room is left there.
            let isFirst = spot.slot == 0
            let half = stage.hourWidth / 2
            let from = isFirst ? 0 : spot.point.x - half
            let across = isFirst ? stage.first + half : stage.hourWidth
            let room = stage.kind == .wide
                ? across / 7.6 * layout.line.y(at: from + across / 2) / 180
                : across / (isFirst ? 267.8 / 11 : 7.535) * stage.low / 210
            let isSnow = Falling(spot.hour.condition) == .snow
            // A cloudburst of fifty millimetres would be a wall.
            for _ in 0..<Int(((3 + min(spot.hour.precipitationAmount, 12) * 4) * room).rounded()) {
                let x = from + dice.next() * across
                let y = dice.next() * (layout.line.y(at: x) - 14)
                let light = 0.22 + dice.next() * 0.4
                if isWord(x, y) || isWord(x - 4, y + 16) { continue }
                if isSnow {
                    dots.append(Dot(center: CGPoint(x: x, y: y), radius: 0.7 + dice.next() * 1.3, light: light + 0.15))
                } else {
                    drops.append(Drop(from: CGPoint(x: x, y: y), length: 9 + dice.next() * 15, light: light))
                }
            }
        }
    }
}
