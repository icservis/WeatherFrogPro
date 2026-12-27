import SwiftUI
import WeatherFrogKit

/// The colours of the light by the height of the sun, in degrees.
struct SunLight: Sendable {
    private let stops: [(height: Double, color: LinearColor)]

    private init(_ stops: [(Double, UInt32)]) {
        self.stops = stops.map { (height: $0.0, color: LinearColor(hex: $0.1)) }
    }

    /// The sky: red at the horizon, gold, and blue when the sun is high.
    static func sky(isDark: Bool, kind: SunArc.Kind) -> SunLight {
        // In the dark gold and blue mix to grey, and a sun that stays up often ends there: a broad band of it.
        if isDark, kind == .staysUp {
            return SunLight([
                (-1, 0xb34a35), (3, 0xa8602f), (8, 0xa8692f), (12, 0xa37c4a), (16, 0x5c84a0), (22, 0x3b76a8),
                (50, 0x2768ae),
            ])
        }
        return SunLight(isDark
            ? [(-1, 0xb34a35), (3, 0xa8602f), (8, 0x8f7440), (14, 0x5f7a80), (22, 0x3b76a8), (50, 0x2768ae)]
            : [(-1, 0xff8560), (3, 0xffa564), (8, 0xffd38a), (14, 0xf7ecd0), (22, 0xb5def6), (50, 0x74bdf3)])
    }

    /// The line: dawn, the golden hour and the full light of noon.
    static func line(isDark: Bool) -> SunLight {
        SunLight(isDark
            ? [(-3, 0xc06fb4), (1, 0xff6f63), (8, 0xff9438), (18, 0xffb933), (36, 0xffd75a), (60, 0xffeb9c)]
            : [(-3, 0xb860a8), (1, 0xf85f55), (8, 0xff8a2b), (18, 0xffa31a), (36, 0xffb017), (60, 0xffba20)])
    }

    subscript(height: Double) -> LinearColor {
        guard let next = stops.firstIndex(where: { $0.height > height }) else { return stops[stops.count - 1].color }
        guard next > 0 else { return stops[0].color }
        let (from, to) = (stops[next - 1], stops[next])
        return from.color.mixed(to.color, (height - from.height) / (to.height - from.height))
    }

    /// From the highest point of the sun down to the ground, or to its lowest point when it stays up.
    func gradient(down arc: SunArc) -> Gradient {
        let noon = arc.noon
        let foot = max(arc.peak + 1, min(arc.foot, arc.horizon))
        let morning = (0...48).map { noon * (1 - CGFloat($0) / 48) }.filter { arc.height(at: $0) <= foot }
        return Gradient(stops: morning.map { share in
            .init(
                color: Color(self[arc.degrees(at: share)]),
                location: (arc.height(at: share) - arc.peak) / (foot - arc.peak))
        })
    }

    /// Across the whole day.
    func gradient(_ arc: SunArc) -> Gradient {
        Gradient(stops: (0...96).map { step in
            let share = CGFloat(step) / 96
            return .init(color: Color(self[arc.degrees(at: share)]), location: share)
        })
    }
}
