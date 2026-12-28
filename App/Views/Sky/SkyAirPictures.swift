import Accelerate
import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// The colours of a cloud of `Tools/sky/air`, on the screen's own scale. `base` is its darkest part, and each light
/// adds its colour to it where it falls fully. So the brightest and the darkest that can come out are said here, and
/// with them how well words can be read on it.
struct AirLights: Sendable, Hashable {
    var base: UInt32
    /// From the side of the sun or the moon.
    var sun: UInt32
    /// For a heap the open sky, for a ceiling the openness towards the land below.
    var open: UInt32
    /// Through where it is thin.
    var back: UInt32

    init(_ base: UInt32, sun: UInt32, open: UInt32, back: UInt32) {
        self.base = base
        self.sun = sun
        self.open = open
        self.back = back
    }

    /// All of it so much weaker.
    func dimmed(_ share: Double) -> AirLights {
        func weak(_ hex: UInt32) -> UInt32 {
            [16, 8, 0].reduce(0) { $0 | UInt32((Double(hex >> $1 & 0xff) * share).rounded()) << $1 }
        }
        return AirLights(weak(base), sun: weak(sun), open: weak(open), back: weak(back))
    }
}

extension SkyPicture {
    /// A cloud of `Tools/sky/air` in its colours.
    /// - Parameters:
    ///   - share: so much of it, from its first column on, comes once more after the last, for one that repeats. Laid
    ///     over each other two of them pass into one another without a line, also where one sees through.
    ///   - top: so much of its height is left out, where nobody would see it.
    static func air(
        _ asset: String, _ lights: AirLights, lap share: Double = 0, without top: Double = 0
    ) -> SkyPicture {
        var picture = SkyPicture(name: "\(asset) \(lights) \(share) \(top)") {
            guard let image = SkyStock.asset(asset) else { return nil }
            let lap = Int((share * Double(image.width)).rounded())
            let height = image.height - Int((top * Double(image.height)).rounded())
            guard let context = SkyStock.canvas(CGSize(width: image.width + lap, height: height)),
                  let data = context.data
            else { return nil }
            for left in lap > 0 ? [0, image.width] : [0] {
                context.draw(image, in: CGRect(x: left, y: 0, width: image.width, height: image.height))
            }
            var pixels = vImage_Buffer(
                data: data, height: vImagePixelCount(context.height), width: vImagePixelCount(context.width),
                rowBytes: context.bytesPerRow)
            // In memory blue, green, red and alpha.
            func row(_ hex: UInt32) -> [Int16] {
                [0, 8, 16].map { Int16((Double(hex >> UInt32($0) & 0xff) * 256 / 255).rounded()) }
            }
            let matrix = row(lights.back) + [0] + row(lights.open) + [0] + row(lights.sun) + [0]
                + row(lights.base) + [256]
            vImageMatrixMultiply_ARGB8888(&pixels, &pixels, matrix, 256, nil, nil, vImage_Flags(kvImageNoFlags))
            vImageClipToAlpha_RGBA8888(&pixels, &pixels, vImage_Flags(kvImageNoFlags))
            for row in 0..<(lap > 0 ? context.height : 0) {
                let line = data.advanced(by: row * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
                for column in 0..<lap {
                    let come = (Double(column) + 0.5) / Double(lap)
                    for (pixel, share) in [(column, come), (image.width + column, 1 - come)] {
                        // Together the two cover as much as one of them alone would.
                        let cover = Double(line[pixel * 4 + 3]) / 255
                        guard cover > 0 else { continue }
                        let part = (1 - pow(1 - cover, share)) / cover
                        for channel in 0..<4 {
                            line[pixel * 4 + channel] = UInt8((Double(line[pixel * 4 + channel]) * part).rounded(.down))
                        }
                    }
                }
            }
            return context.makeImage()
        }
        if let rows = AirRows.all[asset] {
            picture.tone = { rows.tone(lights, down: top + $0 * (1 - top)) }
        }
        return picture
    }

    /// Light or haze from a point, falling off softly to nothing at the sides of the picture.
    static func glow(_ hex: UInt32, _ light: Double, core: Double = 0) -> SkyPicture {
        soft("glow", hex, light, core, CGSize(width: 256, height: 256)) { x, y in
            let far = min(1, hypot(x * 2 - 1, y * 2 - 1))
            let fall = far < core ? 1 : pow(1 - (far - core) / (1 - core), 2)
            return fall * (1 - 0.35 * (far - core))
        }
    }

    /// A haze that is thickest at its foot, or at `middle` between 0 above and 1.
    static func haze(_ hex: UInt32, _ light: Double, middle: Double = 1) -> SkyPicture {
        let share = { @Sendable (y: Double) -> Double in
            let far = y < middle ? (middle - y) / middle : (y - middle) / max(0.001, 1 - middle)
            return pow(cos(min(1, far) * .pi / 2), 2)
        }
        var picture = soft("haze", hex, light, middle, CGSize(width: 64, height: 320)) { _, y in share(y) }
        picture.tone = { SkyTone(hex) * min(1, light * share($0)) }
        return picture
    }

    /// One colour that comes up to `from`, a share of the height, and stays.
    static func land(_ color: LinearColor, from: Double) -> SkyPicture {
        let hex = [color.red, color.green, color.blue].reduce(UInt32(0)) {
            $0 << 8 | UInt32((LinearColor.screen($1) * 255).rounded())
        }
        return soft("land", hex, 1, from, CGSize(width: 32, height: 512)) { _, y in
            let come = min(1, y / max(0.001, from))
            return come * come * (3 - 2 * come)
        }
    }

    /// One colour, more or less of it. The dice hide the steps between two shades.
    private static func soft(
        _ kind: String, _ hex: UInt32, _ light: Double, _ form: Double, _ size: CGSize,
        _ share: @escaping @Sendable (_ x: Double, _ y: Double) -> Double
    ) -> SkyPicture {
        SkyPicture(name: "\(kind) \(hex) \(light) \(form)") {
            guard let context = SkyStock.canvas(size), let data = context.data else { return nil }
            var dice = Dice(5)
            for row in 0..<context.height {
                let line = data.advanced(by: row * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
                for column in 0..<context.width {
                    let x = (Double(column) + 0.5) / Double(context.width)
                    let y = (Double(row) + 0.5) / Double(context.height)
                    let part = min(1, max(0, light * share(x, y)))
                    let alpha = min(255, (part * 255 + dice.next()).rounded(.down))
                    guard part > 0 else { continue }
                    for channel in 0..<3 {
                        let color = Double(hex >> UInt32(channel * 8) & 0xff) / 255
                        line[column * 4 + channel] = UInt8(min(alpha, (color * alpha + dice.next()).rounded(.down)))
                    }
                    line[column * 4 + 3] = UInt8(alpha)
                }
            }
            return context.makeImage()
        }
    }
}
