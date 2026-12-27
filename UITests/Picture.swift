import UIKit
import XCTest

/// The pixels of the screen, asked for by points.
struct Picture {
    struct Colour {
        let red, green, blue: UInt8

        /// The relative luminance of WCAG.
        var luminance: Double {
            func linear(_ part: UInt8) -> Double {
                let part = Double(part) / 255
                return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    /// In points.
    let size: CGSize
    private let scale: CGFloat
    private let width: Int
    private let height: Int
    private let bytes: [UInt8]

    @MainActor
    init(_ screenshot: XCUIScreenshot) throws {
        var image = screenshot.image
        // On its side only a mark on the picture says how it is held.
        if image.imageOrientation != .up { image = image.upright() }
        let drawn = try XCTUnwrap(image.cgImage)
        let (width, height) = (drawn.width, drawn.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        try bytes.withUnsafeMutableBytes { space in
            let context = try XCTUnwrap(CGContext(
                data: space.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(drawn, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        size = image.size
        scale = CGFloat(width) / image.size.width
        (self.width, self.height, self.bytes) = (width, height, bytes)
    }

    func colour(x: CGFloat, y: CGFloat) -> Colour {
        colour(column: min(max(0, Int(x * scale)), width - 1), row: min(max(0, Int(y * scale)), height - 1))
    }

    private func colour(column: Int, row: Int) -> Colour {
        let at = (row * width + column) * 4
        return Colour(red: bytes[at], green: bytes[at + 1], blue: bytes[at + 2])
    }

    /// The contrast of the words in the frame: the ground is what most of it shows, the ink the farthest from that.
    /// 1 where nothing is written, `nil` off the screen.
    func contrast(in frame: CGRect) -> Double? {
        let seen = frame.intersection(CGRect(origin: .zero, size: size))
        guard !seen.isNull, seen.width >= 1, seen.height >= 1 else { return nil }
        var all: [Double] = []
        for row in Int(seen.minY * scale)..<min(height, Int(seen.maxY * scale)) {
            for column in Int(seen.minX * scale)..<min(width, Int(seen.maxX * scale)) {
                all.append(colour(column: column, row: row).luminance)
            }
        }
        all.sort()
        // One pixel in two hundred, so that a single one is not taken for ink.
        let few = all.count / 200
        let (darkest, ground, lightest) = (all[few], all[all.count / 2], all[all.count - 1 - few])
        return max((lightest + 0.05) / (ground + 0.05), (ground + 0.05) / (darkest + 0.05))
    }
}

extension UIImage {
    fileprivate func upright() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(at: .zero) }
    }
}
