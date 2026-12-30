import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import Testing

/// The pictures and sounds as they lie in the project.
struct FrogFilesTests {
    private static let app = URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "App")

    private struct Picture {
        let width: Int
        let height: Int
        /// Red, green, blue and alpha of every pixel, colours multiplied by alpha.
        let pixels: [UInt8]

        func alpha(_ x: Int, _ y: Int) -> Int { Int(pixels[(y * width + x) * 4 + 3]) }

        func isSame(as other: Picture, x: Int, y: Int) -> Bool {
            let first = (y * width + x) * 4
            return (first..<first + 4).allSatisfy { abs(Int(pixels[$0]) - Int(other.pixels[$0])) <= 1 }
        }
    }

    private func picture(
        _ name: String, file: String? = nil, in space: String = CGColorSpace.sRGB as String
    ) throws -> Picture {
        try drawn([image(name, file: file)], in: space)
    }

    /// A picture of the edge frog, as large as a screen with `scale` pixels to a point takes it.
    private func edgePicture(_ name: String, at scale: Int) throws -> Picture {
        try picture(name, file: "\(name)@\(scale)x.png")
    }

    private func image(_ name: String, file: String? = nil) throws -> CGImage {
        // What the widgets show as well lies in a catalogue of its own.
        let url = try #require(["Assets", "Rim"]
            .map { Self.app.appending(path: "\($0).xcassets/\(name).imageset/\(file ?? "\(name)@2x.png")") }
            .first { FileManager.default.fileExists(atPath: $0.path) })
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    /// The images on top of each other, the first one lowest.
    private func drawn(_ images: [CGImage], in space: String) throws -> Picture {
        let image = try #require(images.first)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: space as CFString))
        let context = try #require(CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for image in images {
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return withExtendedLifetime(context) { Picture(width: image.width, height: image.height, pixels: pixels) }
    }

    /// An iPhone has three pixels to a point, an iPad and a Mac have two.
    private static let scales = [2, 3]

    @Test(arguments: ["FrogEdgeOpen", "FrogEdgeAsleep", "FrogEdgeHalf", "FrogEdgeClosed"]
        + (1...FrogTiming.fingerPictures).map { "FrogEdgeFinger\($0)" }, scales)
    func edgePicturesShareSizeAndChin(name: String, scale: Int) throws {
        let still = try edgePicture("FrogEdgeOpen", at: scale)
        let layer = try edgePicture(name, at: scale)
        #expect(layer.width == 424 * scale && layer.height == 128 * scale)
        // The chin rests 93.5 points down: solid above, gone just below.
        for x in stride(from: 150, to: 270, by: 10).map({ $0 * scale }) {
            #expect(layer.alpha(x, 185 * scale / 2) == 255)
            #expect(layer.alpha(x, 193 * scale / 2) == 0)
            #expect(layer.alpha(x, 189 * scale / 2) == still.alpha(x, 189 * scale / 2))
        }
    }

    /// A widget has little memory, so it carries the smaller size only, and that one is the app's own.
    @Test(arguments: ["FrogEdgeOpen", "FrogEdgeAsleep"])
    func theWidgetsHaveTheSmallerPictureOnly(name: String) throws {
        let project = Self.app.deletingLastPathComponent()
        let widgets = project.appending(path: "Widgets/WidgetFrog.xcassets/\(name).imageset")
        let pictures = try FileManager.default.contentsOfDirectory(atPath: widgets.path)
            .filter { $0.hasSuffix(".png") }
        #expect(pictures == ["\(name)@2x.png"])
        let ours = try Data(contentsOf: Self.app.appending(path: "Rim.xcassets/\(name).imageset/\(name)@2x.png"))
        #expect(try Data(contentsOf: widgets.appending(path: "\(name)@2x.png")) == ours)
    }

    /// Only the eyes, or only the one finger, may differ from the still picture. Columns and rows in points.
    @Test(arguments: [("FrogEdgeHalf", 97.0..<318.5, 0.0..<74.5), ("FrogEdgeClosed", 97.0..<318.5, 0.0..<74.5)]
        + (1...FrogTiming.fingerPictures).map { ("FrogEdgeFinger\($0)", 325.0..<424.0, 65.0..<128.0) }, scales)
    func nothingElseMoves(frame: (name: String, columns: Range<Double>, rows: Range<Double>), scale: Int) throws {
        let still = try edgePicture("FrogEdgeOpen", at: scale)
        let layer = try edgePicture(frame.name, at: scale)
        var moved = 0
        for y in 0..<layer.height {
            for x in 0..<layer.width {
                let point = (x: Double(x) / Double(scale), y: Double(y) / Double(scale))
                if frame.columns.contains(point.x), frame.rows.contains(point.y) { continue }
                if !layer.isSame(as: still, x: x, y: y) { moved += 1 }
            }
        }
        #expect(moved == 0)
    }

    @Test(arguments: ["Base", "Finger1", "Finger2", "Finger3", "Finger4", "LidsHalf", "LidsClosed"])
    func waitingLayersShareTheSize(name: String) throws {
        let still = try picture("WaitingFrog", file: "waiting-frog@2x.png")
        let layer = try picture("FrogWaiting\(name)")
        #expect(layer.width == still.width && layer.height == still.height)
        // No layer reaches over the outline of the frog.
        let isOutside = (0..<layer.width * layer.height).contains {
            layer.pixels[$0 * 4 + 3] > 8 && still.pixels[$0 * 4 + 3] == 0
        }
        #expect(!isOutside)
    }

    /// When he begins to drum, the layers take the place of the still picture. Nothing may change but the fingers
    /// that move, on a screen of either kind.
    @Test(arguments: [CGColorSpace.sRGB as String, CGColorSpace.displayP3 as String])
    func waitingLayersAtRestGiveTheStillPicture(space: String) throws {
        let still = try picture("WaitingFrog", file: "waiting-frog@2x.png", in: space)
        let layers = try ["Base", "Finger1", "Finger2", "Finger3", "Finger4"].map { try image("FrogWaiting\($0)") }
        let atRest = try drawn(layers, in: space)
        let off = zip(still.pixels, atRest.pixels).map { abs(Int($0) - Int($1)) }
        let offInBrightness = stride(from: 0, to: off.count, by: 4).map {
            (off[$0] * 3 + off[$0 + 1] * 6 + off[$0 + 2]) / 10
        }
        // A few pixels in the seam between two fingers.
        #expect(offInBrightness.count { $0 > 4 } <= 6)
        #expect(off.allSatisfy { $0 <= 24 })
    }

    /// The green of his cheek is stronger than sRGB can show.
    @Test func waitingBaseKeepsTheStrongGreen() throws {
        let still = try picture("WaitingFrog", file: "waiting-frog@2x.png", in: CGColorSpace.displayP3 as String)
        let base = try picture("FrogWaitingBase", in: CGColorSpace.displayP3 as String)
        var changed = 0
        for y in 84...115 {
            for x in 111...150 where !base.isSame(as: still, x: x, y: y) { changed += 1 }
        }
        #expect(changed == 0)
    }

    @Test func heIsTappedOnHisBodyOnly() throws {
        let still = try edgePicture("FrogEdgeOpen", at: 2)
        let body = FrogBody().path(in: CGRect(x: 0, y: 0, width: still.width, height: still.height))
        var (frog, frogInside, inside, emptyInside, sheetInside) = (0, 0, 0, 0, 0)
        for y in 0..<still.height {
            for x in 0..<still.width {
                let isInside = body.contains(CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5))
                let isFrog = still.alpha(x, y) > 8
                frog += isFrog ? 1 : 0
                frogInside += isFrog && isInside ? 1 : 0
                inside += isInside ? 1 : 0
                emptyInside += !isFrog && isInside ? 1 : 0
                // The sheet under his chin.
                if y > 200, (230..<618).contains(x), isInside { sheetInside += 1 }
            }
        }
        #expect(sheetInside == 0)
        #expect(Double(frogInside) > 0.98 * Double(frog))
        #expect(Double(emptyInside) < 0.25 * Double(inside))
    }

    @Test(arguments: [("croak", 0.4...0.6), ("drip", 0.08...0.2), ("tick", 0.01...0.05)])
    func soundsAreShortAndQuiet(name: String, length: ClosedRange<Double>) throws {
        let file = try AVAudioFile(forReading: Self.app.appending(path: "Sounds/\(name).caf"))
        let frames = AVAudioFrameCount(file.length)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
        try file.read(into: buffer)
        let channel = try #require(buffer.floatChannelData)[0]
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        #expect(length.contains(Double(samples.count) / file.processingFormat.sampleRate))
        let peak = 20 * log10(samples.map(abs).max() ?? 0)
        #expect(peak <= -14 && peak > -30)
        // Silence at both ends, and no step into it.
        #expect(samples.first == 0 && samples.last == 0)
        #expect(samples.prefix(8).allSatisfy { abs($0) < 0.02 } && samples.suffix(8).allSatisfy { abs($0) < 0.002 })
    }
}
