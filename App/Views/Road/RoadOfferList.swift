import SwiftUI

/// The places or the towns under the two fields.
struct RoadOfferList: View {
    let offers: RoadOffers
    let palette: Palette
    /// So many are to be seen without scrolling.
    let inSight: Int
    let choose: (RoadEnd) -> Void
    /// Down to the last of those.
    let measured: (CGFloat) -> Void

    /// Over the first line. What scrolls fades out in it.
    static let air: CGFloat = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if offers.hasHere { row(.here) }
                if !offers.areFound, !offers.places.isEmpty {
                    Text("Your places")
                        .roadFont(.subheadline, .semibold)
                        .foregroundStyle(Color(palette.ink2))
                        .padding(.top, Self.air)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(offers.places.prefix(inSight), content: row)
                if let sentence = offers.sentence {
                    Text(sentence)
                        .roadFont(.body)
                        .foregroundStyle(Color(palette.ink2))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Self.air)
                }
            }
            .padding(.top, Self.air)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured($0) }
            ForEach(offers.places.dropFirst(inSight), content: row)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ offer: RoadOffers.Offer) -> some View {
        RoadOfferRow(offer: offer, isStart: offers.end == .from, palette: palette) { choose(offer.end) }
    }
}

private struct RoadOfferRow: View {
    let offer: RoadOffers.Offer
    let isStart: Bool
    let palette: Palette
    let choose: () -> Void

    @ScaledMetric(relativeTo: .body) private var sign = 16

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 14) {
                Image(systemName: offer.end == .here ? "location.fill" : isStart ? "mappin" : "arrow.turn.up.right")
                    .font(.system(size: min(sign, 30), weight: .semibold))
                    .flipsForRightToLeftLayoutDirection(offer.end != .here && !isStart)
                    .foregroundStyle(Color(palette.blue))
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: offer.name).roadFont(.body, .medium)
                    if let area = offer.area {
                        Text(verbatim: area).roadFont(.subheadline).foregroundStyle(Color(palette.ink2))
                    }
                }
                .multilineTextAlignment(.leading)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(FadingButtonStyle())
        .accessibilityElement(children: .combine)
    }
}
