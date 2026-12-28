import SwiftUI
import WeatherFrogKit

/// A sky that stands, in a small frame: one picture, painted once away from the main thread and kept. Until it is
/// there its colours are.
///
/// A widget, which has no time to wait, takes `SkyPicture.sky` and paints it itself.
struct SkyStill: View {
    let weather: SkyWeather
    let room: SkyRoom
    let isDark: Bool

    @State private var painted: (name: String, image: CGImage)?
    @Environment(\.displayScale) private var scale

    var body: some View {
        let picture = SkyPicture.sky(weather, in: room, isDark: isDark, scale: scale)
        let image = SkyStock.shared.ready(picture) ?? painted.flatMap { $0.name == picture.name ? $0.image : nil }
        ZStack {
            if let image {
                Image(decorative: image, scale: scale).resizable()
            } else {
                SkyView(
                    fields: AirSky(weather, in: room, isDark: isDark).fields,
                    ratio: room.size.height / max(1, room.rim))
            }
        }
        .frame(width: room.size.width, height: room.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: picture.name) {
            guard image == nil, let image = await SkyStock.shared.image(picture), !Task.isCancelled else { return }
            painted = (picture.name, image)
        }
    }
}

extension SkyPicture {
    /// A whole sky as it stands at one moment of its drift, with everything but what lies on number and rim.
    static func sky(
        _ weather: SkyWeather, in room: SkyRoom, isDark: Bool, scale: CGFloat, moment: TimeInterval = 0
    ) -> SkyPicture {
        SkyPicture(name: "sky \(weather) \(room) \(isDark) \(scale) \(moment)") {
            let sky = AirSky(weather, in: room, isDark: isDark)
            let front = SkyVeil(id: "before", drifts: sky.before, quiet: [], calm: 1)
            return paint(
                sky.fields, land: room.rim, sky.veils(in: room) + [front], size: room.size,
                view: CGRect(origin: .zero, size: room.size), scale: scale, moment: moment)
        }
    }

    /// - Parameters:
    ///   - land: how far down the lowest colours lie.
    ///   - veils: from the back to the front.
    ///   - size: of the whole sky.
    ///   - view: the part of it that is painted.
    ///   - rows: so many pixels of its height are painted at a time. It takes longer, but each veil needs a canvas of
    ///     its own only for these, and one as large as the whole picture is too much for a widget.
    static func paint(
        _ fields: [SkyField], land: CGFloat, _ veils: [SkyVeil], size: CGSize, view: CGRect, scale: CGFloat,
        moment: TimeInterval = 0, rows: CGFloat = .infinity
    ) -> CGImage? {
        let pixels = CGSize(width: (view.width * scale).rounded(), height: (view.height * scale).rounded())
        guard let context = SkyStock.canvas(pixels) else { return nil }
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -view.minX, y: -view.minY)
        context.interpolationQuality = .high
        if let ground = SkyField.picture(of: fields, ratio: size.height / max(1, land)) {
            // Beside the sky its colours are the same.
            context.draw(ground, upright: CGRect(x: 0, y: 0, width: size.width, height: size.height).union(
                CGRect(x: view.minX, y: 0, width: view.width, height: 1)))
        }
        let bands = rows < pixels.height ? stride(from: 0, to: pixels.height, by: rows).map { row in
            CGRect(
                x: view.minX, y: view.minY + row / scale, width: pixels.width / scale,
                height: min(rows, pixels.height - row) / scale)
        } : [view]
        for veil in veils where !veil.drifts.isEmpty {
            let mask = SkyCalm(quiet: veil.quiet, calm: veil.calm, reach: veil.reach).mask(size)
            for band in bands {
                context.saveGState()
                if bands.count > 1 { context.clip(to: band) }
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                for drift in veil.drifts {
                    // Or the pictures of a whole sky would be unpacked at once.
                    autoreleasepool { drift.draw(in: context, size: size, view: band, moment: moment) }
                }
                if let mask {
                    context.setBlendMode(.destinationIn)
                    context.draw(mask, upright: CGRect(origin: .zero, size: SkyCalm.size(of: mask)))
                }
                context.endTransparencyLayer()
                context.restoreGState()
            }
        }
        return context.makeImage()
    }
}

extension SkyDrift {
    /// - Parameter view: the part of the sky that is painted. What lies beside it is not even unpacked.
    func draw(in context: CGContext, size: CGSize, view: CGRect, moment: TimeInterval = 0) {
        let way = way(at: moment), sway = sway?.offset(at: moment) ?? 0
        let places = corners(in: size).map { corner in
            CGRect(x: corner.x + way.dx + sway, y: corner.y + way.dy, width: frame.width, height: frame.height)
        }.filter { $0.intersects(view) }
        guard !places.isEmpty, let image = picture.paint() else { return }
        context.saveGState()
        context.setAlpha(opacity * (pulse?.still ?? 1))
        for place in places { context.draw(image, upright: place, isMirrored: isMirrored) }
        context.restoreGState()
    }
}

extension SkyField {
    /// The fields painted small, for they are soft. The dice hide the steps between two shades.
    fileprivate static func picture(of fields: [SkyField], ratio: Double) -> CGImage? {
        guard let canvas = SkyStock.canvas(CGSize(width: 48, height: 96)), let data = canvas.data else { return nil }
        var dice = Dice(5)
        for row in 0..<canvas.height {
            let line = data.advanced(by: row * canvas.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            for column in 0..<canvas.width {
                let light = light(
                    of: fields, x: (Double(column) + 0.5) / Double(canvas.width),
                    y: (Double(row) + 0.5) / Double(canvas.height) * ratio)
                for (channel, value) in [light.blue, light.green, light.red].enumerated() {
                    line[column * 4 + channel] = UInt8(min(255, LinearColor.screen(value) * 255 + dice.next()))
                }
                line[column * 4 + 3] = 255
            }
        }
        return canvas.makeImage()
    }
}

extension CGContext {
    /// In a context turned so that it begins at the upper left corner, where a picture would stand on its head.
    func draw(_ image: CGImage, upright place: CGRect, isMirrored: Bool = false) {
        saveGState()
        translateBy(x: isMirrored ? place.maxX : place.minX, y: place.maxY)
        scaleBy(x: isMirrored ? -1 : 1, y: -1)
        draw(image, in: CGRect(origin: .zero, size: place.size))
        restoreGState()
    }
}
