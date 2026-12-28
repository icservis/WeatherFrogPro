import SwiftUI
import WeatherFrogKit

/// Where in the page a part of the sky lies, from the back to the front.
enum SkySlot: Sendable, Hashable {
    /// Behind the words, the number and the sheet. The frame is that of `Stage.sky`.
    case behind
    /// Over the number and the words, behind the sheet.
    case front
    /// On the upper edge of the sheet, behind the frog.
    case rim
}

/// The sky of a phone's page. The slots before the sheet lie over the whole page, from its upper left corner: what
/// stands in them is moved with `follows`, as the rest of the page is.
struct SkyScene: Sendable, Equatable {
    var weather: SkyWeather
    var isDark: Bool
    var stage: Stage
    /// The number at rest, from its own upper left corner.
    var number: TemperatureFigure
    var room: SkyRoom
    /// Another page or a sheet lies over this one, and everything stands still.
    var isCovered = false
    /// With more contrast it is calmer still beside words.
    var isCalm = false

    var motion: Motion { Motion(stage: stage) }
}

/// The weather in a sky, and what it was composed for: all it takes to show the same sky once more, on the way from
/// one page to the next.
struct SkyStand: Sendable, Hashable {
    var weather: SkyWeather
    var room: SkyRoom
}

/// The same clouds as on the page they come from, held where they are there.
struct HeldAir: View {
    let sky: AirSky
    let stand: SkyStand
    let isCalm: Bool

    var body: some View {
        ZStack {
            SkyAirLayers(sky: sky, room: stand.room, isCovered: true, isCalm: isCalm)
            if !sky.before.isEmpty {
                SkyLayers(drifts: sky.before, isCovered: true)
            }
        }
    }
}

extension View {
    /// Lays layers over the whole sky and holds them there while the page is scrolled.
    ///
    /// They keep the size of the sky they were composed for. Where the rim stands lower, pulled down or on its way
    /// from another page, they grow with the sky, or they would end over it.
    func coversSky(_ stage: Stage, composedFor size: CGSize? = nil) -> some View {
        let size = size ?? stage.sky, motion = Motion(stage: stage)
        return frame(width: size.width, height: size.height)
            .follows { motion.air(size, $0) }
            .padding(stage.sides.outward)
    }
}

extension Motion {
    func air(_ size: CGSize, _ scrolled: CGFloat) -> Pose {
        guard stage.sides.isEmpty, size.height > 0 else { return Pose() }
        let scale = max(1, (rim(scrolled) + stage.skyHeight - stage.rim) / size.height)
        return Pose(x: size.width * (1 - scale) / 2, scaleX: scale, scaleY: scale)
    }
}
