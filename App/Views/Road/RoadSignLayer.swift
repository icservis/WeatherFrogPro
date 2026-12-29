import SwiftUI
import WeatherFrogKit

/// The dots and signs of a drive where `RoadMarks` has put them, on a ground that does not move. The live map holds
/// the same views itself, so that they go with it under a finger.
struct RoadSignLayer: View {
    let drive: RoadDrive
    let marks: RoadMarks
    let isSmall: Bool
    let palette: Palette

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(drive.stops) { stop in
                if let spot = marks.spots[stop.id], stop.id != drive.read {
                    RoadDot(hazard: stop.reading?.hazard, isSmall: isSmall, palette: palette).position(spot)
                }
            }
            ForEach(drive.stops) { stop in
                if let frame = marks.frame(of: stop.id) {
                    RoadStandingSign(drive: drive, stop: stop, marks: marks, isSmall: isSmall, palette: palette)
                        .environment(\.layoutDirection, direction)
                        .position(x: frame.midX, y: frame.midY)
                }
            }
            if let spot = marks.spots[drive.read] { RoadReadDot(palette: palette).position(spot) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
