import SwiftUI
import WeatherFrogKit

/// A line and a dot at one hour, with its values beside it.
struct MeteogramReadout: View {
    let point: Meteogram.Point
    let timeZone: TimeZone
    let scale: MeteogramScale
    let chartWidth: CGFloat
    let leadingWidth: CGFloat

    var body: some View {
        let x = scale.x(point.date)

        Rectangle()
            .fill(Color(.ink))
            .frame(width: 1, height: scale.frame.height)
            .position(x: x, y: scale.frame.midY)
        Circle()
            .fill(Color(.temperatureLine))
            .stroke(Color(.card), lineWidth: 2)
            .frame(width: 9, height: 9)
            .position(x: x, y: scale.y(point.position))
        // The place is counted from the chart's leading edge, where the card may start.
        BesideLine(x: x + leadingWidth) {
            MeteogramReadoutCard(hour: point.hour, timeZone: timeZone)
        }
        .frame(width: chartWidth)
        .offset(x: -leadingWidth, y: scale.frame.minY)
    }
}

/// Puts its view after the line, or before it when there is no room, and never outside the width.
private struct BesideLine: Layout {
    let x: CGFloat
    private let gap: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.first?.sizeThatFits(.unspecified).height ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first else { return }
        let width = card.sizeThatFits(.unspecified).width
        let after = x + gap
        let preferred = after + width <= bounds.width ? after : x - gap - width
        let leading = min(max(preferred, 0), max(bounds.width - width, 0))
        card.place(at: CGPoint(x: bounds.minX + leading, y: bounds.minY), proposal: .unspecified)
    }
}

private struct MeteogramReadoutCard: View {
    let hour: HourForecast
    let timeZone: TimeZone

    @Environment(\.weatherFormat) private var format

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: hour.date.formatted(.inZone(timeZone).weekday(.abbreviated).hour().minute()))
                .foregroundStyle(Color(.softText))
            Text(format.temperature(hour.temperature))
                .font(.headline)
            Text(
                "\(Text(kind)) \(format.rainAmount(hour.precipitationAmount)), \(format.percent(hour.precipitationChance))",
                comment: "Chart readout: rain, snow or sleet, its amount in the hour, then its chance.")
            Text("Wind \(format.windSpeed(hour.wind.speed))", comment: "Chart readout: wind speed.")
            if let gust = hour.wind.gust {
                Text("Gusts \(format.windSpeed(gust))", comment: "Chart readout: speed of wind gusts.")
            }
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(Color(.ink))
        .padding(8)
        .background(Color(.card), in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.line)) }
        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
        .fixedSize()
    }

    private var kind: LocalizedStringResource {
        switch hour.precipitation {
        case .snow: .snowfallKind
        case .sleet, .mixed: "Sleet"
        case .hail: "Hail"
        case .rain, .none, .unknown: "Rain"
        }
    }
}
