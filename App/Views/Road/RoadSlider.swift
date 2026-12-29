import SwiftUI
import WeatherFrogKit

/// The time of leaving, for a finger that slides over sixteen hours.
struct RoadSlider: View {
    let leaving: Date
    /// What can be chosen.
    let choice: ClosedRange<Date>
    let zone: TimeZone
    /// The time with its day.
    let spoken: String
    let palette: Palette
    let leave: (Date) -> Void

    @State private var hours: RoadHours
    /// How far beside its middle a finger has the knob, as long as one slides.
    @State private var grip: CGFloat?
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        leaving: Date, choice: ClosedRange<Date>, zone: TimeZone, spoken: String, palette: Palette,
        leave: @escaping (Date) -> Void
    ) {
        (self.leaving, self.choice, self.zone, self.spoken) = (leaving, choice, zone, spoken)
        (self.palette, self.leave) = (palette, leave)
        _hours = State(initialValue: RoadHours(showing: leaving, in: zone))
    }

    var body: some View {
        GeometryReader { space in
            let knob = RoadKnob(width: space.size.width, isMirrored: direction == .rightToLeft)
            ZStack(alignment: .topLeading) {
                track(knob)
                names(knob)
                handle
                    .offset(x: knob.x(hours.share(of: leaving)) - RoadKnob.size / 2)
                    // Under a finger it is where that is. After a tap it goes there.
                    .animation(grip == nil && !reduceMotion ? .smooth(duration: 0.2) : nil, value: leaving)
            }
            .frame(width: space.size.width, height: 44, alignment: .topLeading)
            .contentShape(.rect)
            .slides(RoadSlide { start, place in
                slide(knob, from: start, to: place)
            } ended: {
                grip = nil
                hours = hours.showing(leaving)
            })
        }
        .frame(height: 44)
        // Counted from the left, and mirrored by the rule.
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: leaving) { if grip == nil { hours = hours.showing(leaving) } }
        .onChange(of: zone) { hours = RoadHours(showing: leaving, in: zone) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Leave", comment: "On a drive, before the time at which one leaves."))
        .accessibilityValue(Text(verbatim: spoken))
        .accessibilityAdjustableAction { way in
            switch way {
            case .increment: leave(hours.date(1, stepsFrom: leaving, within: choice))
            case .decrement: leave(hours.date(-1, stepsFrom: leaving, within: choice))
            @unknown default: break
            }
        }
    }

    private func slide(_ knob: RoadKnob, from start: CGFloat, to place: CGFloat) {
        let grip = grip ?? knob.grip(at: start, knob: hours.share(of: leaving))
        self.grip = grip
        let date = hours.date(at: knob.share(at: place - grip), within: choice)
        if date != leaving { leave(date) }
    }

    // MARK: What is seen

    /// What is over is paler.
    private func track(_ knob: RoadKnob) -> some View {
        let whole = Color(palette.well).opacity(palette.wellOpacity * 1.3)
        let pale = Color(palette.well).opacity(palette.wellOpacity * 0.5)
        let open = hours.open(within: choice)
        let ends = open.map { [ends(of: knob, $0.lowerBound), ends(of: knob, $0.upperBound)].sorted() } ?? [0, 0]
        return Capsule()
            .fill(LinearGradient(
                stops: [
                    .init(color: pale, location: ends[0]), .init(color: whole, location: ends[0]),
                    .init(color: whole, location: ends[1]), .init(color: pale, location: ends[1]),
                ],
                startPoint: .leading, endPoint: .trailing))
            .overlay {
                if let outline = palette.outline { Capsule().strokeBorder(Color(outline), lineWidth: 1) }
            }
            .frame(width: knob.width, height: 6)
            .offset(y: RoadKnob.size / 2 - 3)
    }

    /// From 0 to 1 of the track, which goes on past the first and the last place of the knob.
    private func ends(of knob: RoadKnob, _ share: Double) -> CGFloat {
        let x = knob.x(share)
        if share <= 0 { return knob.isMirrored ? 1 : 0 }
        if share >= 1 { return knob.isMirrored ? 0 : 1 }
        return x / max(1, knob.width)
    }

    private func names(_ knob: RoadKnob) -> some View {
        let open = hours.open(within: choice)
        return ForEach(hours.marks, id: \.hour) { mark in
            Text(verbatim: hours.name(of: mark, locale: locale))
                .roadFont(.footnote, .medium)
                .foregroundStyle(Color(palette.ink2))
                .opacity(open?.contains(mark.share) == true ? 1 : 0.45)
                .fixedSize()
                .position(x: knob.x(mark.share), y: 33)
        }
        // Nine of them have to stand beside each other and under the knob, and those with "AM" are longer.
        .dynamicTypeSize(...(hours.hasLongNames(locale) ? DynamicTypeSize.large : .xxLarge))
    }

    private var handle: some View {
        Circle()
            .fill(.white)
            .overlay {
                if let outline = palette.outline { Circle().strokeBorder(Color(outline), lineWidth: 1.5) }
            }
            .frame(width: RoadKnob.size, height: RoadKnob.size)
            .shadow(color: .black.opacity(0.28), radius: 4, y: 1.5)
    }
}
