import SwiftUI
import WeatherFrogKit

/// A small sky, painted once away from the main thread and kept. Until it is there its colours are, and the one
/// before while another is painted.
struct SmallSkyView: View {
    let sky: SmallSky
    /// It may be painted already, and what is painted is kept.
    var isPainted = true

    @State private var painted: (name: String, image: CGImage)?
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let picture = sky.picture(scale: scale)
        let image = SkyStock.shared.ready(picture) ?? painted?.image
        ZStack {
            if let image {
                Image(decorative: image, scale: scale).resizable().transition(.opacity)
            } else {
                SkyColors(
                    weather: sky.weather, isDark: sky.isDark,
                    part: sky.top / sky.room.rim...(sky.top + sky.size.height / sky.share) / sky.room.rim)
            }
        }
        .frame(width: sky.size.width, height: sky.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: isPainted ? picture.name : nil) {
            guard isPainted else { return painted = nil }
            guard painted?.name != picture.name else { return }
            guard let image = await SkyStock.shared.imageInTurn(picture), !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { painted = (picture.name, image) }
        }
    }
}

/// The colours of a sky from the top down, without anything that stands in it.
struct SkyColors: View {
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
