import CoreGraphics
import Foundation

/// One picture in the sky, or a row or a field of the same one, on its slow way across.
///
/// A plain value: `SkyLayers` hands it to the system, which moves it, and `SkyStill` draws it standing.
struct SkyDrift: Sendable, Hashable, Identifiable {
    /// The axes on which the picture comes again and again.
    struct Repeats: OptionSet, Sendable, Hashable {
        let rawValue: Int
        static let across = Repeats(rawValue: 1)
        static let down = Repeats(rawValue: 2)
        static let both: Repeats = [.across, .down]
    }

    /// The same as long as it is the same cloud. With another picture or opacity it then goes on where it is.
    var id: String
    var picture: SkyPicture
    /// The upper left corner of one of them at the moment 0, and the size of the picture, in points.
    var frame: CGRect
    var repeats: Repeats = .across
    /// From one to the next. Without it one begins where the other ends, for pictures without a seam.
    var period: CGSize?
    /// Points a second. Only along the axes on which it repeats.
    var speed = CGVector.zero
    var opacity = 1.0
    /// Mirrored from left to right, for a light that comes from the other side.
    var isMirrored = false
    var sway: SkySway?
    var pulse: SkyPulse?

    var step: CGSize { period ?? frame.size }

    /// How far it has come after so many seconds: less than one period.
    func way(at moment: TimeInterval) -> CGVector {
        func share(_ speed: CGFloat, _ step: CGFloat) -> CGFloat {
            step > 0 ? (speed * moment).truncatingRemainder(dividingBy: step) : 0
        }
        return CGVector(
            dx: repeats.contains(.across) ? share(speed.dx, step.width) : 0,
            dy: repeats.contains(.down) ? share(speed.dy, step.height) : 0)
    }

    /// The seconds after which it looks the same again along each axis, `nil` where it stands.
    var turns: (across: TimeInterval?, down: TimeInterval?) {
        (
            repeats.contains(.across) && speed.dx != 0 ? step.width / abs(speed.dx) : nil,
            repeats.contains(.down) && speed.dy != 0 ? step.height / abs(speed.dy) : nil
        )
    }

    /// Where all of them stand at the moment 0, so that a sky of this size is never without one on the way.
    func corners(in size: CGSize) -> [CGPoint] {
        let across = Self.places(
            from: frame.minX, length: frame.width, step: step.width, room: size.width, speed: speed.dx,
            sway: sway?.width ?? 0, repeats: repeats.contains(.across))
        let down = Self.places(
            from: frame.minY, length: frame.height, step: step.height, room: size.height, speed: speed.dy,
            sway: 0, repeats: repeats.contains(.down))
        return down.flatMap { y in across.map { CGPoint(x: $0, y: y) } }
    }

    private static func places(
        from start: CGFloat, length: CGFloat, step: CGFloat, room: CGFloat, speed: CGFloat, sway: CGFloat,
        repeats: Bool
    ) -> [CGFloat] {
        guard repeats, step > 0 else { return [start] }
        // On its way each moves by up to one step, and that must not leave a gap where it came from.
        let least = -length - sway - (speed > 0 ? step : 0)
        let most = room + sway + (speed < 0 ? step : 0)
        let first = Int(((least - start) / step).rounded(.down)) + 1
        let last = Int(((most - start) / step).rounded(.up)) - 1
        return first <= last ? (first...last).map { start + CGFloat($0) * step } : []
    }
}

/// To and fro, as flakes in calm air: `width` to either side, there and back in `period` seconds.
struct SkySway: Sendable, Hashable {
    var width: CGFloat
    var period: TimeInterval

    func offset(at moment: TimeInterval) -> CGFloat { width * sin(moment / period * 2 * .pi) }
}

/// Light that comes and goes: a flash, a twinkle, a breath. It multiplies the opacity.
struct SkyPulse: Sendable, Hashable {
    struct Beat: Sendable, Hashable {
        /// Seconds from the beginning of the period.
        var time: TimeInterval
        var light: Double
    }

    /// In order. Between them the light changes evenly, and from the last it goes back to the first.
    var beats: [Beat]
    var period: TimeInterval
    /// While everything stands still: what a good still picture shows.
    var still: Double

    /// The beats with one at the beginning and one at the end of the period.
    var course: [Beat] {
        guard let first = beats.first, let last = beats.last, period > 0 else { return [] }
        let rest = max(0, period - last.time) + first.time
        let share = rest > 0 ? (period - last.time) / rest : 0
        let seam = last.light + (first.light - last.light) * share
        return [Beat(time: 0, light: seam)] + beats.filter { $0.time > 0 && $0.time < period }
            + [Beat(time: period, light: seam)]
    }
}
