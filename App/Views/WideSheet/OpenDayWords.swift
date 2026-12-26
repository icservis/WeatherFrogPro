import SwiftUI
import WeatherFrogKit

/// What an opened day tells: beside its column, in the place of the values or over the river.
struct OpenDayWords: View {
    let tale: DayWords
    let index: Int
    let river: LyingRiver
    let columns: RiverColumns
    let plan: SheetPlan
    let type: WideType
    let palette: Palette
    let showHours: (Date) -> Void

    /// The words come once there is room for them, and go at once.
    private static let coming = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.08).delay(0.27)), removal: .identity)

    var body: some View {
        let form = plan.form
        let left = columns.lefts[index]
        let beside = left + columns.column + 8
        ZStack(alignment: .topLeading) {
            if form.kind != .place, let course = tale.course {
                CourseShape(path: river.course(course, day: index, midnight: tale.date, in: columns))
            }
            if form.kind == .side {
                head
                    .fixedSize()
                    .offset(x: beside)
                DayFactLines(facts: tale.facts, type: type, palette: palette)
                    .fixedSize()
                    .frame(width: columns.widths[index] - 8, alignment: .topTrailing)
                    .offset(x: left)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    head
                    FlowLayout(gap: DayWidths.factGap) {
                        ForEach(tale.shortFacts, id: \.text) { WidePhrase(phrase: $0, type: type, palette: palette) }
                    }
                    .padding(.top, form.air)
                    .accessibilityElement(children: .combine)
                }
                .frame(width: form.words, alignment: .topLeading)
                .offset(x: form.kind == .place ? plan.stage.valuesX - plan.stage.daysX : beside)
            }
            if tale.hasHours {
                HoursButton(palette: palette, hasSymbol: true, font: type.name.font) { showHours(tale.date) }
                    .fixedSize()
                    .offset(x: form.kind == .place ? SheetPlan.overhang : beside, y: columns.height)
            }
        }
        .transition(Self.coming)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(tale.head, id: \.text) { WidePhrase(phrase: $0, type: type, palette: palette) }
            }
            .accessibilityElement(children: .combine)
            if !tale.parts.isEmpty {
                FlowLayout(gap: plan.form.gap) {
                    ForEach(tale.parts) { part in
                        DayPartWords(
                            part: part, hasSymbol: plan.form.hasSymbols, type: type, palette: palette)
                    }
                }
                .padding(.top, plan.form.air)
            }
        }
    }
}

/// Words with lines as far apart as drawn, whatever the font would like.
struct WidePhrase: View {
    let phrase: Phrase
    let type: WideType
    let palette: Palette

    var body: some View {
        Text(phrase.attributed(type, strong: Color(palette.ink)))
            .font(type.body.font)
            .tracking(type.body.tracking)
            .foregroundStyle(Color(palette.ink2))
            .modifier(LineHeight(style: type.body))
            .accessibilityLabel(phrase.spoken ?? phrase.text)
    }
}

/// The system sets lines closer than they are drawn. What is missing goes between them, and half of it over the
/// first and under the last one.
struct LineHeight: ViewModifier {
    let style: WideType.Style

    /// What the system gives a line, which rounds each part of it on the Mac.
    private var own: CGFloat {
        let font = DigitFont.of(size: style.size, weight: .regular)
        #if os(macOS)
        return font.ascender.rounded() + (-font.descender).rounded(.up)
        #else
        return font.lineHeight
        #endif
    }

    func body(content: Content) -> some View {
        let missing = max(0, style.line - own)
        content
            .lineSpacing(missing)
            .padding(.vertical, missing / 2)
    }
}

private struct DayFactLines: View {
    let facts: [Phrase]
    let type: WideType
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(facts, id: \.text) { WidePhrase(phrase: $0, type: type, palette: palette) }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct DayPartWords: View {
    let part: DayWords.Part
    let hasSymbol: Bool
    let type: WideType
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: part.name)
                .font(type.body.font)
                .tracking(type.body.tracking)
                .frame(height: type.body.line)
            HStack(spacing: 4 * type.scale) {
                Text(verbatim: part.temperature)
                    .font(type.name.font)
                    .tracking(type.name.tracking)
                    .foregroundStyle(Color(palette.ink))
                    .accessibilityLabel(part.spokenTemperature)
                if hasSymbol {
                    WeatherSymbol(name: part.symbolName, palette: palette)
                        .sized(12.8 * type.scale)
                        .frame(width: DayWidths.symbolWidth(part.symbolName, type), alignment: .leading)
                        .accessibilityLabel(Text(part.condition.name))
                }
            }
            .frame(height: type.name.line)
            if let chance = part.chance {
                Text(verbatim: chance)
                    .font(type.smallStrong.font)
                    .foregroundStyle(Color(palette.blue))
                    .frame(height: type.small.line)
                    .accessibilityLabel(Text(
                        "Chance of precipitation \(chance)", comment: "The variable is a percentage."))
            }
        }
        .foregroundStyle(Color(palette.ink2))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

private struct CourseShape: View {
    let path: Path

    var body: some View {
        ZStack {
            path.stroke(.black.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            path.stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
