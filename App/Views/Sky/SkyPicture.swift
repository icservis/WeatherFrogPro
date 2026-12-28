import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// A picture of the sky and how it is painted. Two with the same name are the same picture, so the name says
/// everything that the painting depends on.
struct SkyPicture: Sendable, Hashable {
    let name: String
    /// Runs away from the main thread and is asked once.
    let paint: @Sendable () -> CGImage?
    /// Of a cover or a haze: the colour it has on the whole so far down its frame, from 0 to 1. See `SkyTones`.
    var tone: (@Sendable (Double) -> SkyTone)?

    static func == (one: Self, other: Self) -> Bool { one.name == other.name }
    func hash(into hasher: inout Hasher) { hasher.combine(name) }
}

extension SkyPicture {
    /// A tile drawn by hand that repeats without a seam: what reaches over one side comes in on the other.
    /// - Parameters:
    ///   - size: in points.
    ///   - reach: how far anything reaches over the side.
    ///   - draw: from the upper left corner, in points.
    static func tile(
        _ name: String, size: CGSize, scale: CGFloat = 2, reach: CGFloat,
        draw: @escaping @Sendable (CGContext) -> Void
    ) -> SkyPicture {
        SkyPicture(name: "\(name) \(size.width)x\(size.height)@\(scale)") {
            let pixels = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
            guard let context = SkyStock.canvas(pixels) else { return nil }
            context.translateBy(x: 0, y: pixels.height)
            context.scaleBy(x: pixels.width / size.width, y: -pixels.height / size.height)
            let room = CGRect(origin: .zero, size: size)
            for across in -1...1 {
                for down in -1...1 {
                    let moved = room.offsetBy(dx: CGFloat(across) * size.width, dy: CGFloat(down) * size.height)
                    guard moved.insetBy(dx: -reach, dy: -reach).intersects(room) else { continue }
                    context.saveGState()
                    context.translateBy(x: moved.minX, y: moved.minY)
                    draw(context)
                    context.restoreGState()
                }
            }
            return context.makeImage()
        }
    }
}

extension LinearColor {
    /// The value as the screen's own scale has it, in which pictures are stored.
    static func screen(_ value: Double) -> Double {
        value <= 0.0031308 ? max(0, value) * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
    }

    fileprivate var text: String {
        [red, green, blue].map { String(format: "%02x", Int((Self.screen($0) * 255).rounded())) }.joined()
    }

    /// A light so much weaker, on the screen's own scale.
    func dimmed(_ share: Double) -> LinearColor {
        let share = pow(max(0, share), 2.4)
        return LinearColor(red: red * share, green: green * share, blue: blue * share)
    }
}

/// Painted pictures, kept while there is room for them.
@MainActor
final class SkyStock {
    static let shared = SkyStock()
    nonisolated static let isWidget = Bundle.main.bundleURL.pathExtension == "appex"

    private let painted = NSCache<NSString, CGImage>()
    /// Of its own, or the layers of the page would push out the strips of the list, which lies under it.
    private let small = NSCache<NSString, CGImage>()
    private var underWay: [SkyPicture: Task<CGImage?, Never>] = [:]
    private var turn: Task<Void, Never>?

    private init() {
        // As much as all the layers of one phone's sky may take.
        small.totalCostLimit = 20 << 20
        painted.totalCostLimit = 40 << 20
    }

    /// What is painted already, at once.
    func ready(_ picture: SkyPicture) -> CGImage? {
        let name = picture.name as NSString
        return painted.object(forKey: name) ?? small.object(forKey: name)
    }

    func image(_ picture: SkyPicture, isSmall: Bool = false) async -> CGImage? {
        if let image = ready(picture) { return image }
        let task = underWay[picture] ?? Task(priority: .userInitiated) { await Self.painted(picture) }
        underWay[picture] = task
        let image = await task.value
        underWay[picture] = nil
        if let image { keep(image, picture, in: isSmall ? small : painted) }
        return image
    }

    /// For a picture that is made for one size of its page. While the page changes its size, as a window under a hand,
    /// each of its sizes would be painted, all at once, and none of them seen.
    func imageAtRest(_ picture: SkyPicture) async -> CGImage? {
        if let image = ready(picture) { return image }
        guard (try? await Task.sleep(for: .milliseconds(80))) != nil else { return nil }
        return await image(picture)
    }

    /// Paints the suns while the weather is still on its way. Each takes longer than all the clouds of a sky, and would
    /// come after them.
    func prepareSuns(isDark: Bool) async {
        for mood in isDark ? [AirMood.dim, .dimHeat] : [.day, .heat] {
            guard let sun = AirFairTones(mood, low: 0).sun, !Task.isCancelled else { continue }
            _ = await image(.airSun(sun))
        }
    }

    /// After those that were asked for before it, for pictures each of which needs much room while it is painted.
    func imageInTurn(_ picture: SkyPicture) async -> CGImage? {
        let before = turn
        let task = Task { () -> CGImage? in
            await before?.value
            return Task.isCancelled ? nil : await image(picture, isSmall: true)
        }
        turn = Task { _ = await task.value }
        return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }

    /// For what cannot wait, as in a widget, which has no room to keep it, see `CanvasFile`.
    func now(_ picture: SkyPicture) -> CGImage? {
        if let image = ready(picture) { return image }
        let image = picture.paint()
        if let image, !Self.isWidget { keep(image, picture, in: painted) }
        return image
    }

    private func keep(_ image: CGImage, _ picture: SkyPicture, in store: NSCache<NSString, CGImage>) {
        store.setObject(image, forKey: picture.name as NSString, cost: image.bytesPerRow * image.height)
    }

    @concurrent nonisolated private static func painted(_ picture: SkyPicture) async -> CGImage? { picture.paint() }

    /// The layout that screens take without another copy.
    /// - Parameter isInFile: see `CanvasFile`.
    nonisolated static func canvas(_ pixels: CGSize, isInFile: Bool = isWidget) -> CGContext? {
        let width = max(1, Int(pixels.width)), height = max(1, Int(pixels.height))
        let row = (width * 4 + 63) & ~63
        // A file takes longer, so small ones are not worth it.
        let file = isInFile && height * row > 1 << 20 ? CanvasFile(length: height * row) : nil
        return CGColorSpace(name: CGColorSpace.sRGB).flatMap {
            CGContext(
                data: file?.bytes, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: file == nil ? 0 : row, space: $0,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue,
                releaseCallback: { file, _ in file.map { Unmanaged<CanvasFile>.fromOpaque($0).release() } },
                releaseInfo: file.map { Unmanaged.passRetained($0).toOpaque() })
        }
    }

    nonisolated static func asset(_ name: String) -> CGImage? {
        #if os(macOS)
        NSImage(named: name)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        UIImage(named: name)?.cgImage
        #endif
    }
}
