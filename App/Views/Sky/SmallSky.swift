import CoreGraphics
import WeatherFrogKit

/// The sky of a page in a small frame, where it stands: seen through a slit as in the list of places, or from
/// farther away, as in a widget. Both show what the page shows, only less of it.
struct SmallSky: Sendable, Hashable {
    var weather: SkyWeather
    var isDark: Bool
    /// The frame, in points.
    var size: CGSize
    /// The sky it is a part of, in points of its own.
    var room: SkyRoom
    /// How far down in that sky the frame begins.
    var top: CGFloat = 0
    /// How large the sky is drawn.
    var share: CGFloat = 1
    /// How far everything in that sky is moved to the left, as if one looked a little to its side.
    var aside: CGFloat = 0
    /// The large number, in the sky's points. Not the room's: that one is a page's, with nothing but sky beside it.
    var number = CGRect.zero
    /// Which height counts as the land for the colours, where it is not that of the clouds.
    var horizon: CGFloat?
    /// For who wants more contrast: next to nothing behind words and number.
    var isCalmest = false
    /// How much larger stars are than the rest, or they would be too small to be seen.
    var stars: CGFloat = 1

    private var isFair: Bool { weather.cover <= .some && !weather.isFogged }
    /// Whether the words are white. White clouds are left behind them less than behind dark ones.
    var isDim: Bool { isDark || [.night, .frost, .rain].contains(weather.backdrop) }
    /// So much of the clouds is left behind words and number.
    private var calm: Double { isCalmest ? 0.15 : isDim ? 0.4 : 0.7 }

    private var sky: AirSky { AirSky(weather, in: room, isDark: isDark) }

    /// From the back to the front, with everything that would be under the number and may not be there left out.
    private func veils(of sky: AirSky) -> [SkyVeil] {
        let words = room.quiet + (number.isEmpty ? [] : [number])
        var before = sky.before
        func move(_ drifts: inout [SkyDrift]) {
            for index in drifts.indices {
                // A haze lies from edge to edge.
                if !drifts[index].id.hasSuffix("haze") { drifts[index].frame.origin.x -= aside }
            }
        }
        move(&before)
        return sky.veils(in: room).map { veil in
            var veil = veil
            move(&veil.drifts)
            // A flash or a blinding disc has no place under figures so small.
            veil.drifts.removeAll { $0.id.hasPrefix("bolt") }
            switch veil.id {
            case "clouds":
                let hasClouds = weather.cover > .none
                veil.drifts.removeAll {
                    hasClouds && $0.id == "sun"
                        // Small clouds in a row would be a line through the figures.
                        || $0.id == "far row" && number.maxY > room.rim - 12
                }
                // Dark words are read on every light cover but not on its dark bellies.
                guard isCalmest || isFair || !isDim else { return veil }
                (veil.quiet, veil.calm, veil.reach) = (words, calm, 30)
            case "stars":
                veil.quiet = words
                for index in veil.drifts.indices {
                    veil.drifts[index].frame.size.width *= stars
                    veil.drifts[index].frame.size.height *= stars
                }
            default:
                veil.quiet = words
                // Small letters are read over less than the large ones of a page.
                veil.calm *= isCalmest ? 0 : 0.4
            }
            return veil
        } + [SkyVeil(id: "before", drifts: before, quiet: words, calm: isCalmest ? 0 : 0.1)]
    }

    /// One picture as large as the frame.
    /// - Parameter rows: see `SkyPicture.paint`. They make no other picture.
    func picture(scale: CGFloat, rows: CGFloat = .infinity) -> SkyPicture {
        SkyPicture(name: "small \(self) \(scale)") {
            let sky = sky
            return SkyPicture.paint(
                sky.fields, land: horizon ?? room.rim, veils(of: sky), size: room.size,
                view: CGRect(x: 0, y: top, width: size.width / share, height: size.height / share),
                scale: scale * share, rows: rows)
        }
    }
}

extension SmallSky {
    /// The rim of the page whose sky the list shows a part of. It is about there on every phone.
    static let pageRim: CGFloat = 400

    /// How far down in the sky of a page the slit lies through which the list shows it.
    /// - Parameter rim: of that page.
    static func slit(_ weather: SkyWeather, rim: CGFloat) -> CGFloat {
        if weather.isFogged { return rim * 0.36 }
        // Where the blue looks through, or the bellies of the clouds.
        if weather.cover == .broken, weather.fall == .none { return rim * 0.4 }
        if weather.cover > .some { return rim * 0.27 }
        if weather.cover == .none {
            // High among the stars, or under the sun.
            return weather.isDaylight ? rim * 0.52 : rim * 0.2
        }
        // The heads of the clouds that stand over the land.
        return max(0, rim - (weather.cover < .some ? 188 : 208))
    }

    /// The same for a strip of this height. A high one, as with the largest text, looks up farther, for under the
    /// land there is no more sky.
    static func slit(_ weather: SkyWeather, rim: CGFloat, height: CGFloat, aside: CGFloat) -> CGFloat {
        max(0, min(slit(weather, rim: rim) + aside, rim + underLand - height))
    }

    /// How far the sky of a page goes on behind the land.
    private static let underLand: CGFloat = 60

    /// How far to its side a place looks at most, see `aside(of:)`.
    static let mostAside: CGFloat = 60

    /// Each place shows another part of its sky, or a few with the same weather would look like a pattern.
    static func aside(of place: String) -> CGVector {
        // The same at every start.
        var dice = Dice(place.unicodeScalars.reduce(90) { ($0 * 31 + Int($1.value)) % 9973 } + 1)
        _ = dice.next()
        return CGVector(dx: (dice.next() * 100 - 45).rounded(), dy: (dice.next() * 30 - 12).rounded())
    }

    /// From where to where the clouds stand in a page so wide.
    private static func free(_ width: CGFloat, isMirrored: Bool) -> ClosedRange<CGFloat> {
        let start = min(width - 90, 215 + 0.8 * (width - 402))
        return isMirrored ? 0...width - start : start...width
    }

    /// A strip in the list of places.
    /// - Parameters:
    ///   - aside: see `aside(of:)`.
    ///   - size: the picture is a little higher at times, and to be cut at the foot.
    ///   - words: name and weather, in the frame of the strip, as they lie on the screen.
    ///   - number: the temperature, likewise.
    init(
        strip weather: SkyWeather, isDark: Bool, size: CGSize, aside: CGVector, words: CGRect, number: CGRect,
        isMirrored: Bool, isCalmest: Bool = false
    ) {
        // In steps: the strips grow and shrink by a few points to fill the page, which is no reason to paint anew.
        func step(_ value: CGFloat, _ rule: FloatingPointRoundingRule) -> CGFloat { (value / 8).rounded(rule) * 8 }
        let size = CGSize(width: size.width, height: step(size.height / 2, .up) * 2)
        let top = Self.slit(weather, rim: Self.pageRim, height: size.height, aside: aside.dy)
        func place(_ frame: CGRect) -> CGRect {
            guard !frame.isEmpty else { return .zero }
            let left = step(frame.minX, .down), head = step(frame.minY, .down)
            return CGRect(
                x: left, y: head + top, width: step(frame.maxX, .up) - left, height: step(frame.maxY, .up) - head)
        }
        self.init(
            weather: weather, isDark: isDark, size: size,
            room: SkyRoom(
                size: CGSize(width: size.width, height: max(Self.pageRim + Self.underLand, size.height)),
                rim: Self.pageRim,
                quiet: words.isEmpty ? [] : [place(words)], free: Self.free(size.width, isMirrored: isMirrored),
                isMirrored: isMirrored),
            top: top, aside: aside.dx, number: place(number), isCalmest: isCalmest)
    }
}
