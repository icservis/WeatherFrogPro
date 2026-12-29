import SwiftUI
import WeatherFrogKit

/// The sign of a stop, in a frame that reaches to the stop itself: a map holds it by a point within it.
struct RoadStandingSign: View {
    let drive: RoadDrive
    let stop: RoadDrive.Stop
    let marks: RoadMarks
    let isSmall: Bool
    let palette: Palette

    @Environment(\.weatherFormat) private var format
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        if let frame = marks.frame(of: stop.id), let sign = marks.signs[stop.id],
           let words = RoadSignWords(stop, trip: drive.trip, isSmall: isSmall, format: format) {
            RoadSign(words: words, isRead: stop.id == drive.read, isSmall: isSmall, palette: palette)
                .environment(\.layoutDirection, direction)
                .position(x: sign.midX - frame.minX, y: sign.midY - frame.minY)
                .frame(width: frame.width, height: frame.height)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// Where the stop is within that frame.
    static func anchor(_ stop: RoadStop.ID, _ marks: RoadMarks) -> UnitPoint {
        guard let frame = marks.frame(of: stop), let spot = marks.spots[stop] else { return .center }
        return UnitPoint(x: (spot.x - frame.minX) / frame.width, y: (spot.y - frame.minY) / frame.height)
    }
}

/// The signs out of sight, to know their room before they stand on the map.
struct RoadSignMeasures: View {
    let drive: RoadDrive
    let isSmall: Bool
    let palette: Palette
    @Binding var sizes: [RoadStop.ID: CGSize]

    @Environment(\.weatherFormat) private var format

    var body: some View {
        ZStack {
            ForEach(drive.stops) { stop in
                if let words = RoadSignWords(stop, trip: drive.trip, isSmall: isSmall, format: format) {
                    RoadSign(words: words, isRead: stop.id == drive.read, isSmall: isSmall, palette: palette)
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { sizes[stop.id] = $0 }
                        .onDisappear { sizes[stop.id] = nil }
                }
            }
        }
        .hidden()
        .accessibilityHidden(true)
    }
}
