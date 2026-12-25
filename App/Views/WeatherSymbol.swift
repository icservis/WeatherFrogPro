import SwiftUI
import WeatherFrogKit

/// A condition's SF Symbol in the colours of its parts. Not multicolor: its white clouds vanish
/// on a light background.
struct WeatherSymbol: View {
    let name: String
    /// The colours of the page it stands on, else the app's own.
    var palette: Palette?
    /// In one colour, as tinted widgets are: the parts are told apart by how opaque they are, and only what falls
    /// has the second colour, given here.
    var flatAccent: Color?

    /// Raised on the selected row of a list, where one light colour is all that stays readable.
    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        let layers = Self.layers[name] ?? [.cloud]
        Image(systemName: name)
            .symbolVariant(.fill)
            .symbolRenderingMode(.palette)
            .foregroundStyle(style(layers, 0), style(layers, 1), style(layers, 2))
    }

    private func style(_ layers: [Layer], _ index: Int) -> AnyShapeStyle {
        if backgroundProminence == .increased { return AnyShapeStyle(.primary) }
        let layer = layers[min(index, layers.count - 1)]
        if let flatAccent { return AnyShapeStyle(layer.flat(flatAccent)) }
        return AnyShapeStyle(palette.map { Color(layer.color(in: $0)) } ?? Color(layer.color))
    }

    private enum Layer {
        case cloud, sun, moon, star, rain

        var color: ColorResource {
            switch self {
            case .cloud: .cloud
            case .sun: .sun
            case .moon, .star: .moon
            case .rain: .rain
            }
        }

        func flat(_ accent: Color) -> Color {
            switch self {
            case .cloud: .white.opacity(0.72)
            case .star: .white.opacity(0.8)
            case .sun, .moon: .white
            case .rain: accent
            }
        }

        func color(in palette: Palette) -> LinearColor {
            switch self {
            case .cloud: palette.cloud
            case .sun: palette.sun
            case .moon: palette.moon
            case .star: palette.star
            case .rain: palette.drop
            }
        }
    }

    /// The colours in the order of each symbol's own layers, which is not the order of the words
    /// in its name. Checked by drawing every one with loud colours. A bolt that lies in the same
    /// layer as the cloud keeps the cloud's colour.
    private static let layers: [String: [Layer]] = [
        "sun.max": [.sun],
        "moon": [.moon],
        "moon.stars": [.moon, .star],
        "moon.zzz": [.moon],
        "cloud": [.cloud],
        "cloud.sun": [.cloud, .sun],
        "cloud.moon": [.cloud, .moon],
        "cloud.fog": [.cloud],
        "sun.haze": [.cloud, .sun],
        "sun.dust": [.cloud, .sun],
        "moon.haze": [.cloud, .moon],
        "moon.dust": [.cloud, .moon],
        "smoke": [.cloud],
        "wind": [.cloud],
        "tornado": [.cloud],
        "tropicalstorm": [.cloud],
        "hurricane": [.cloud],
        "cloud.drizzle": [.cloud, .rain],
        "cloud.rain": [.cloud, .rain],
        "cloud.heavyrain": [.cloud, .rain],
        "cloud.sleet": [.cloud, .rain],
        "cloud.hail": [.cloud, .rain],
        "cloud.snow": [.cloud, .rain],
        "cloud.sun.rain": [.cloud, .sun, .rain],
        "cloud.moon.rain": [.cloud, .moon, .rain],
        "cloud.bolt": [.cloud, .sun],
        "cloud.bolt.rain": [.cloud, .rain],
        "cloud.sun.bolt": [.cloud, .sun],
        "cloud.moon.bolt": [.cloud, .moon],
        "snow": [.rain],
        "snowflake": [.rain],
        "wind.snow": [.cloud, .rain],
        "thermometer.sun": [.cloud, .sun, .cloud],
        "thermometer.snowflake": [.cloud, .rain, .cloud],
        "thermometer.high": [.cloud],
        "thermometer.low": [.cloud],
        "sunrise": [.cloud, .sun],
        "sunset": [.cloud, .sun],
        "sun.horizon": [.cloud, .sun],
    ]
}
