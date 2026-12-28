import Foundation
import simd

/// Ice cloud, very high: a few brushed locks of fine hair, combed one way and curled up at one end. It is so thin that
/// it has no light side, so only its thickness is painted and the app gives it one colour.
struct Cirrus {
    var seed: Int
    /// How much of the picture has any, and how far the locks lean.
    var cover: Float = 0.5, lean: Float = -0.16

    private func dice(_ x: Int, _ y: Int, _ salt: Int) -> SIMD2<Float> {
        var h = UInt32(truncatingIfNeeded: x &* 73_856_093 ^ y &* 19_349_663 ^ (seed &+ salt) &* 83_492_791)
        h ^= h >> 16; h = h &* 0x7feb_352d; h ^= h >> 15; h = h &* 0x846c_a68b; h ^= h >> 16
        let turn = Float(h & 0xffff) / 65535 * 2 * .pi
        return SIMD2(cos(turn), sin(turn))
    }

    private func soft(_ p: SIMD2<Float>, _ salt: Int) -> Float {
        let low = p.rounded(.down), f = p - low, x = Int(low.x), y = Int(low.y)
        let u = f * f * f * (f * (f * 6 - 15) + 10)
        func corner(_ a: Int, _ b: Int) -> Float { simd_dot(dice(x + a, y + b, salt), f - SIMD2(Float(a), Float(b))) }
        return simd_mix(simd_mix(corner(0, 0), corner(1, 0), u.x), simd_mix(corner(0, 1), corner(1, 1), u.x), u.y)
    }

    private func softs(_ p: SIMD2<Float>, _ octaves: Int, _ salt: Int, rough: Float = 0.5) -> Float {
        var sum: Float = 0, share: Float = 1, at = p
        for octave in 0..<octaves { sum += share * soft(at, salt + octave); at *= 2.03; share *= rough }
        return sum
    }

    /// The thickness at a place: `x` from 0 to `width`, `y` from 0 to 1.
    func thickness(_ x: Float, _ y: Float, width: Float) -> Float {
        var p = SIMD2(x, y - lean * x)
        // Locks bend slowly along their way, and their tails curl.
        p.y += 0.13 * softs(SIMD2(p.x * 1.1, p.y * 1.4), 3, 50)
        p.x += 0.10 * softs(p * 2.2, 2, 60)
        let hair = softs(SIMD2(p.x * 1.3, p.y * 17), 6, 10, rough: 0.62)
        let locks = softs(SIMD2(p.x * 1.0, p.y * 3.6), 3, 20)
        let patch = softs(SIMD2(p.x * 0.9, p.y * 1.3), 2, 30)
        let side = simd_smoothstep(0, 0.35, min(x, width - x)) * simd_smoothstep(0, 0.22, min(y, 1 - y))
        let body = simd_smoothstep(0.0, 0.75, locks * 1.1 + patch * 0.9 + hair * 0.28 + (cover - 0.5))
        return side * body * simd_clamp(0.62 + 0.75 * hair, 0, 1)
    }
}
