import SwiftUI
import WeatherFrogKit

/// The sky of a page while it flies between that page and its strip: the same clouds in the same places, held at the
/// moment they had, or will go on from. As on the page at rest, but wider on both sides by `SmallSky.mostAside`, where
/// a strip may look.
struct FlightAir: View, Equatable {
    let stand: SkyStand
    let isDark: Bool
    let isCalm: Bool

    /// The colours go on under the sheet, which lies lower on its way.
    private static let lap: CGFloat = 240

    var body: some View {
        let sky = AirSky(stand.weather, in: stand.room, isDark: isDark)
            .widened(by: SmallSky.mostAside, in: stand.room.size.width)
        let stand = SkyStand(weather: stand.weather, room: stand.room.widened(by: SmallSky.mostAside))
        let size = CGSize(width: stand.room.size.width, height: max(stand.room.size.height, stand.room.rim + Self.lap))
        ZStack(alignment: .topLeading) {
            SkyView(fields: sky.fields, ratio: size.height / max(1, stand.room.rim))
                .frame(width: size.width, height: size.height)
            HeldAir(sky: sky, stand: stand, isCalm: isCalm)
                .frame(width: stand.room.size.width, height: stand.room.size.height)
        }
    }
}
