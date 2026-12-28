import SwiftUI
import WeatherFrogKit

/// A small sky, painted once away from the main thread and kept. Until it is there its colours are, or the one
/// before if the same words can be read on it.
struct SmallSkyView: View {
    /// What the colour of the words on a sky hangs on.
    private struct Look: Equatable {
        let backdrop: Backdrop
        let isDark: Bool
    }

    let sky: SmallSky
    /// It may be painted already, and what is painted is kept.
    var isPainted = true

    @State private var painted: (name: String, look: Look, image: CGImage)?
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let picture = sky.picture(scale: scale)
        let look = Look(backdrop: sky.weather.backdrop, isDark: sky.isDark)
        let image = SkyStock.shared.ready(picture) ?? painted.flatMap { $0.look == look ? $0.image : nil }
        ZStack {
            // They stay under the picture. If they went while it comes, one could look through both.
            SkyColors(
                weather: sky.weather, isDark: sky.isDark,
                part: sky.top / sky.room.rim...(sky.top + sky.size.height / sky.share) / sky.room.rim)
                .equatable()
            if let image {
                Image(decorative: image, scale: scale).resizable().transition(.opacity)
            }
        }
        .frame(width: sky.size.width, height: sky.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: isPainted ? picture.name : nil) {
            guard isPainted else { return painted = nil }
            guard painted?.name != picture.name else { return }
            guard let image = await SkyStock.shared.imageInTurn(picture), !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { painted = (picture.name, look, image) }
        }
    }
}

/// The colours of a sky from the top down, without anything that stands in it.
struct SkyColors: View, Equatable {
    let weather: SkyWeather
    let isDark: Bool
    /// From where to where, with the land at 1.
    var part: ClosedRange<CGFloat> = 0...1

    var body: some View {
        let tones = SkyTones(weather, isDark: isDark)
        LinearGradient(
            colors: (0...8).map {
                Color(tones.light(down: part.lowerBound + (part.upperBound - part.lowerBound) * Double($0) / 8))
            },
            startPoint: .top, endPoint: .bottom)
    }
}
