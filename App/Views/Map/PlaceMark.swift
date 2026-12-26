import SwiftUI
import WeatherFrogKit

/// A place on the map: a point in the colour of its temperature and a label. A tap opens its weather.
struct PlaceMark: View {
    /// What a finger gets, the point in its middle.
    static let target: CGFloat = 44

    let place: Place
    let weather: PlaceListWeather.Row?
    let side: LabelSide
    let palette: Palette
    /// In a wide window, see `PlaceMarkLabel`.
    var isWide = false
    /// There a voice says why a place has no temperature.
    var isMissing = false
    let choose: () -> Void

    @Environment(\.weatherFormat) private var format

    var body: some View {
        Button(action: choose) {
            HStack(spacing: LabelSide.gap - Self.target / 2) {
                if side == .leading { label }
                Circle()
                    .fill(Color(weather.map { TemperatureScale.color(celsius: $0.temperature) } ?? palette.ink2))
                    .stroke(.white, lineWidth: 3)
                    .frame(width: 15, height: 15)
                    .modifier(MapShadow(opacity: 0.45))
                    .frame(width: Self.target, height: Self.target)
                if side == .trailing { label }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(side == .hidden ? 0 : 1)
        .allowsHitTesting(side != .hidden)
        // Points are placed from the left, whatever the language.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(Text(verbatim: PlaceText.name(place)))
        .accessibilityValue(value)
    }

    private var value: Text {
        if let weather { return Text(verbatim: format.spokenTemperature(weather.temperature)) }
        return isMissing ? Text("The weather is unavailable right now.") : Text(verbatim: "")
    }

    /// Where the point is within the view.
    static func anchor(_ side: LabelSide, label: CGFloat) -> UnitPoint {
        let width = target / 2 + LabelSide.gap + label
        return switch side {
        case .trailing: UnitPoint(x: target / 2 / width, y: 0.5)
        case .leading: UnitPoint(x: 1 - target / 2 / width, y: 0.5)
        case .none, .hidden: .center
        }
    }

    private var label: some View { PlaceMarkLabel(place: place, weather: weather, palette: palette, isWide: isWide) }
}

/// The name and the temperature, on paper.
struct PlaceMarkLabel: View {
    let place: Place
    let weather: PlaceListWeather.Row?
    let palette: Palette
    /// As large on a Mac as on an iPad.
    var isWide = false

    @Environment(\.weatherFormat) private var format

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: PlaceText.name(place))
            if let weather {
                Text(verbatim: format.temperature(weather.temperature)).fontWeight(.bold)
            }
        }
        .modifier(LabelText(isWide: isWide))
        .lineLimit(1)
        .foregroundStyle(Color(palette.ink))
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 5)
        .background(Color(palette.paper), in: .rect(cornerRadius: 15))
        .overlay {
            if let outline = palette.outline {
                RoundedRectangle(cornerRadius: 15).strokeBorder(Color(outline), lineWidth: 1.5)
            }
        }
        .modifier(MapShadow(opacity: 0.22))
        .fixedSize()
        // Larger ones would hide the map.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct LabelText: ViewModifier {
    let isWide: Bool

    func body(content: Content) -> some View {
        if isWide {
            content.wideText(.subheadline, weight: .medium)
        } else {
            content.font(.subheadline.weight(.medium)).tracking(-0.25)
        }
    }
}

/// The marked point. In the dark it is light, and its ring as dark as the paper.
struct PinDot: View {
    let palette: Palette

    var body: some View {
        Circle()
            .fill(Color(palette.ink))
            .stroke(palette.isDark ? Color(palette.paper) : .white, lineWidth: 3)
            .frame(width: 21, height: 21)
            .modifier(MapShadow(opacity: 0.45))
            .accessibilityElement()
            .accessibilityLabel(Text("map.marker", comment: "Title under the marker on the map: a pin, a noun."))
            .accessibilityAddTraits(.isImage)
            // A tap beside a place's label must not end here.
            .allowsHitTesting(false)
    }
}

/// Lifts what is drawn off the map.
private struct MapShadow: ViewModifier {
    let opacity: Double

    func body(content: Content) -> some View {
        content.compositingGroup().shadow(color: Color(LinearColor(hex: 0x001432)).opacity(opacity), radius: 2.5, y: 1)
    }
}
