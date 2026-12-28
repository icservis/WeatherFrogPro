import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

/// A widget paints in a file and a few rows at a time. That may not be seen.
struct CanvasFileTests {
    @Test func aPictureOutlivesTheCanvasInItsFile() throws {
        func image(isInFile: Bool) throws -> CGImage {
            let canvas = try #require(SkyStock.canvas(CGSize(width: 901, height: 600), isInFile: isInFile))
            for place in 0..<20 {
                canvas.setFillColor(CGColor(srgbRed: Double(place) / 20, green: 0.4, blue: 0.7, alpha: 0.6))
                // Whole pixels: round forms come out a little different when others are painted at the same moment.
                canvas.fill(CGRect(x: place * 42, y: place * 27, width: 180, height: 120))
            }
            return try #require(canvas.makeImage())
        }
        // Others in the same place, had it been given back.
        let images = try (0..<8).map { _ in try image(isInFile: true) }
        let plain = try bytes(image(isInFile: false))
        for image in images { #expect(try bytes(image) == plain) }
    }

    @Test func withoutAFolderThereIsNone() {
        #expect(CanvasFile(length: 1 << 20, in: URL(filePath: "/nowhere")) == nil)
    }

    @Test func nothingIsLeftInTheFolder() throws {
        let folder = URL.temporaryDirectory.appending(path: "CanvasFileTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try #require(CanvasFile(length: 1 << 20, in: folder))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
        file.bytes.storeBytes(of: 7, toByteOffset: (1 << 20) - 1, as: UInt8.self)
        #expect(file.bytes.load(fromByteOffset: (1 << 20) - 1, as: UInt8.self) == 7)
    }

    /// Neither a seam between two rows nor anything left out at one.
    @Test(arguments: SkyRoomTests.Look.all, [2, 3] as [CGFloat])
    func paintedInRowsItIsTheSamePicture(look: SkyRoomTests.Look, scale: CGFloat) throws {
        // At a scale of 3 half a pixel is left over at the side.
        let sky = SmallSky(
            strip: look.weather, isDark: false, size: CGSize(width: 327.5, height: 365), aside: .zero,
            words: CGRect(x: 20, y: 22, width: 90, height: 40), number: CGRect(x: 20, y: 80, width: 120, height: 90),
            isMirrored: false)
        let whole = try bytes(try #require(sky.picture(scale: scale).paint()))
        let rows = try bytes(try #require(sky.picture(scale: scale, rows: 256).paint()))
        #expect(whole.count == rows.count)
        // Tilted rain is rounded in another way here and there.
        #expect(zip(whole, rows).allSatisfy { abs(Int($0) - Int($1)) <= 3 })
    }

    /// Row by row, for canvases may end their rows differently.
    private func bytes(_ image: CGImage) throws -> [UInt8] {
        let data = try #require(image.dataProvider?.data) as Data
        return (0..<image.height).flatMap { row in
            data[(row * image.bytesPerRow)..<(row * image.bytesPerRow + image.width * 4)]
        }
    }
}
