import SwiftUI
import WeatherFrogKit

/// What the sign of a stop says, in finished words.
struct RoadSignWords: Sendable, Hashable {
    /// Symbol and degrees, `nil` as long as no weather is known.
    struct Weather: Sendable, Hashable {
        let symbol: String
        let degrees: String
    }

    let weather: Weather?
    /// None on a small sign.
    let time: String?

    /// `nil` when there would be nothing on the sign.
    init?(_ stop: RoadDrive.Stop, trip: RoadTrip, isSmall: Bool, format: WeatherFormat) {
        weather = stop.reading.map {
            Weather(symbol: $0.hour.symbolName, degrees: format.temperature($0.hour.temperature))
        }
        time = isSmall ? nil : trip.time(at: stop.stop, format)
        if weather == nil, time == nil { return nil }
    }
}

/// The weather of a stop on the map: symbol, degrees and time, or on a small one without the time.
struct RoadSign: View {
    let words: RoadSignWords
    let isRead: Bool
    let isSmall: Bool
    let palette: Palette

    @ScaledMetric(relativeTo: .body) private var symbol = 17
    @ScaledMetric(relativeTo: .body) private var smallSymbol = 15
    @ScaledMetric(relativeTo: .body) private var height = 34
    @ScaledMetric(relativeTo: .body) private var smallHeight = 28

    /// A line along the inside of the other kind sticks out at both ends.
    static let shape = Capsule(style: .circular)

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var isSolid

    /// Only in pictures from a Mac, where no text grows.
    private var growth: CGFloat { RoadText.body.growth(min(typeSize, .xxxLarge)) }

    var body: some View {
        HStack(spacing: isSmall ? 4 : 5) {
            if let weather = words.weather {
                WeatherSymbol(name: weather.symbol, palette: palette.onSigns)
                    .font(.system(size: (isSmall ? smallSymbol : symbol) * growth))
                Text(verbatim: weather.degrees)
                    .roadFont(isSmall ? .subheadline : .body, .semibold)
            }
            if let time = words.time {
                Text(verbatim: time)
                    .roadFont(.footnote)
                    .foregroundStyle(Color(palette.ink2))
            }
        }
        .foregroundStyle(Color(palette.ink))
        .fixedSize()
        .padding(.horizontal, isSmall ? 8 : 10)
        .frame(height: (isSmall ? smallHeight : height) * growth)
        .background(palette.signGround(isSolid: isSolid), in: Self.shape)
        .overlay {
            if let outline = palette.outline { Self.shape.strokeBorder(Color(outline), lineWidth: 1.5) }
        }
        .padding(isRead ? RoadSigns.ring : 0)
        .background(isRead ? Color(palette.blue) : .clear, in: Self.shape)
        .shadow(color: .black.opacity(0.2), radius: 7, y: 3)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
