import SwiftUI

/// A condition's SF Symbol in the colours of its parts. Not multicolor: its white clouds vanish
/// on a light background.
struct WeatherSymbol: View {
    let name: String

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
        return AnyShapeStyle(Color(layers[min(index, layers.count - 1)].color))
    }

    private enum Layer {
        case cloud, sun, moon, rain

        var color: ColorResource {
            switch self {
            case .cloud: .cloud
            case .sun: .sun
            case .moon: .moon
            case .rain: .rain
            }
        }
    }

    /// The colours in the order of each symbol's own layers, which is not the order of the words
    /// in its name. Checked by drawing every one with loud colours. A bolt that lies in the same
    /// layer as the cloud keeps the cloud's colour.
    private static let layers: [String: [Layer]] = [
        "sun.max": [.sun],
        "moon": [.moon],
        "moon.stars": [.moon],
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
