import CoreGraphics
import Foundation
import ImageIO
import Testing

/// The clouds as they lie in the project, for the app and once more, half as large, for the widgets.
@Suite struct CloudFilesTests {
    private static let project = URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    private static let app = "App/Views/Sky/SkyAir.xcassets", widgets = "Widgets/WidgetSky.xcassets"

    private static let single = ["Cumulus", "CumulusWide", "CumulusSmall", "CumuliFar", "Cirrus"]
    /// They go round the sky, so their right side goes on at their left one.
    private static let round = ["Ceiling", "Storm", "Broken", "Fog"]
    private static let large = ["CeilingLarge", "StormLarge", "BrokenLarge"]

    private struct Lights {
        let width: Int
        let height: Int
        /// Sun, open, back and how thick it is, for every pixel.
        let values: [UInt8]

        init(_ name: String, in catalogue: String, width wanted: Int? = nil) throws {
            let file = project.appending(path: "\(catalogue)/SkyAir\(name).imageset/SkyAir\(name).heic")
            let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil), "\(name) is not in \(catalogue)")
            let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            let width = wanted ?? image.width, height = image.height * width / image.width
            var values = [UInt8](repeating: 0, count: width * height * 4)
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            try values.withUnsafeMutableBytes { bytes in
                let context = try #require(CGContext(
                    data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            (self.width, self.height, self.values) = (width, height, values)
        }

        /// The most that any light changes from one of these places to another one so far away.
        func change(across: Int, down: Int, columns: Range<Int>? = nil) -> Int {
            var most = 0
            for y in 0..<height - down {
                for x in columns ?? 0..<width - across {
                    let one = (y * width + x) * 4, other = ((y + down) * width + x + across) * 4
                    for light in 0..<4 { most = max(most, abs(Int(values[one + light]) - Int(values[other + light]))) }
                }
            }
            return most
        }

        /// The thickest there is at the border.
        var border: Int {
            let rows = (0..<height).flatMap { [$0 * width, $0 * width + width - 1] }
            let columns = (0..<width).flatMap { [$0, (height - 1) * width + $0] }
            return (rows + columns).map { Int(values[$0 * 4 + 3]) }.max() ?? 0
        }
    }

    /// Painted without its `blur` a cloud goes from nothing to white within a hundredth of its width.
    @Test(arguments: single + round + large, [app, widgets])
    func everyCloudIsSoft(name: String, catalogue: String) throws {
        // The widgets show no page that is as wide.
        guard !(catalogue == Self.widgets && Self.large.contains(name)) else { return }
        let lights = try Lights(name, in: catalogue, width: 500)
        let most = max(lights.change(across: 5, down: 0), lights.change(across: 0, down: 5))
        #expect(most < (Self.single.contains(name) ? 120 : 190))
    }

    /// Softened it is larger, and its picture has to have the room for that.
    @Test(arguments: single, [app, widgets])
    func noCloudIsCutOff(name: String, catalogue: String) throws {
        #expect(try Lights(name, in: catalogue).border <= 4)
    }

    @Test(arguments: round, [app, widgets])
    func whatGoesRoundHasNoSeam(name: String, catalogue: String) throws {
        let lights = try Lights(name, in: catalogue)
        #expect(lights.change(across: lights.width - 1, down: 0, columns: 0..<1) < 40)
    }

    /// Whoever paints the one has to paint the other.
    @Test(arguments: single + round)
    func theWidgetsHaveTheSameClouds(name: String) throws {
        let small = try Lights(name, in: Self.widgets)
        let same = try Lights(name, in: Self.app, width: small.width)
        #expect(small.height == same.height)
        let apart = zip(small.values, same.values).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        // Ice clouds have a thickness and no lights, so with them a small number is a large difference.
        #expect(Double(apart) / Double(max(1, small.values.count)) < 1.5)
    }
}
