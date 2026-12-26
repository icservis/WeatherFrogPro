import SwiftUI
import WeatherFrogKit

/// Where the wind comes from and how strong it is.
struct WindSection: View {
    let forecast: Forecast
    let now: Date
    let palette: Palette
    let format: WeatherFormat

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let wind = forecast.headline(at: now)?.wind, wind.speed.isFinite {
            let from = WindFrom(wind)
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20)) : AnyLayout(HStackLayout(spacing: 20))
            layout {
                // Without a direction there is nothing to draw.
                if let from {
                    WindRose(wind: wind, isCalm: from == .calm, palette: palette)
                        .padding(.leading, -5)
                }
                WindWords(wind: wind, from: from, palette: palette, format: format)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct WindWords: View {
    let wind: Wind
    let from: WindFrom?
    let palette: Palette
    let format: WeatherFormat

    @ScaledMetric(relativeTo: .largeTitle) private var speedSize = 40

    var body: some View {
        let speed = format.windParts(wind.speed)
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let from { Text(from.line(locale: format.locale)) } else { Text("Wind") }
            }
            .modifier(SmallLabel(palette: palette))
            UnitText(value: speed.value, unit: speed.unit, unitFont: .body.weight(.medium))
                .font(.system(size: speedSize))
                .tracking(-1.4)
                .foregroundStyle(Color(palette.ink))
                .accessibilityLabel(format.spokenWindSpeed(wind.speed))
            if let gust = wind.gust, gust.isFinite {
                Text("Gusts \(format.windSpeed(gust))", comment: "Chart readout: speed of wind gusts.")
                    .modifier(SmallLabel(palette: palette))
                    .padding(.top, 6)
                    .accessibilityLabel(Text(
                        "Gusts \(format.spokenWindSpeed(gust))", comment: "Chart readout: speed of wind gusts."))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The air as it streams to where it goes: the stronger the wind, the more lines. The compass lies as on
/// a map, whichever way people read.
struct WindRose: View {
    /// The measures in points. The words beside it say the same, so it does not grow with the text.
    struct Look: Sendable, Hashable {
        var size: CGFloat = 132
        var letters: CGFloat = 60
        var letterSize: CGFloat = 13
        var radius: CGFloat = 46
        var arrow: CGFloat = 5
        var line: CGFloat = 2.5

        /// Beside the ten days of a wide window.
        static let small = Look(size: 86, letters: 39, letterSize: 12, radius: 28.5, arrow: 4, line: 2)
    }

    let wind: Wind
    let isCalm: Bool
    let palette: Palette
    var look = Look()

    var body: some View {
        ZStack {
            if isCalm {
                Circle().stroke(Color(palette.ink).opacity(0.42), lineWidth: look.line)
                    .frame(width: look.radius * 12 / 23, height: look.radius * 12 / 23)
            } else {
                WindStream(speed: wind.speed, color: Color(palette.ink), look: look)
                    .rotationEffect(.degrees(wind.direction + 180))
            }
            Group {
                Text("compass.north", comment: "Short for north, on a compass.").offset(y: -look.letters)
                Text("compass.east", comment: "Short for east, on a compass.").offset(x: look.letters)
                Text("compass.south", comment: "Short for south, on a compass.").offset(y: look.letters)
                Text("compass.west", comment: "Short for west, on a compass.").offset(x: -look.letters)
            }
            // The words beside it say the same and grow with the text.
            .font(.system(size: look.letterSize, weight: .semibold))
            .foregroundStyle(Color(palette.ink2))
        }
        .frame(width: look.size, height: look.size)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// Bent lines that stream upwards, the middle one with the head of an arrow.
private struct WindStream: View {
    let speed: Double
    let color: Color
    let look: WindRose.Look

    var body: some View {
        // An odd number, so that one is in the middle.
        let count = min(7, max(3, Int((min(speed, 20) / 2).rounded()) * 2 + 1))
        let radius = look.radius
        // The bends and the head of the arrow, against those of the large rose.
        let part = radius / 46
        let gap = 2 * radius / CGFloat(count + 1)
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for index in 0..<count {
                let place = index - count / 2
                let x = CGFloat(place) * gap
                // Every second line is shorter, and those beside the arrow's head leave room for it.
                let half = sqrt(radius * radius - x * x) * (place.isMultiple(of: 2) ? 1 : 0.74)
                let front = abs(place) == 1 ? min(half, 27 * part) : half
                var line = Path()
                line.move(to: CGPoint(x: x, y: half))
                line.addCurve(
                    to: CGPoint(x: x, y: -front), control1: CGPoint(x: x - 4.5 * part, y: half * 0.4),
                    control2: CGPoint(x: x + 4.5 * part, y: -front * 0.4))
                if place == 0 {
                    line.move(to: CGPoint(x: -10 * part, y: 11 * part - front))
                    line.addLine(to: CGPoint(x: 0, y: -front))
                    line.addLine(to: CGPoint(x: 10 * part, y: 11 * part - front))
                }
                context.stroke(
                    line, with: .color(color.opacity(place == 0 ? 1 : 0.42)),
                    style: StrokeStyle(lineWidth: place == 0 ? look.arrow : look.line, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
