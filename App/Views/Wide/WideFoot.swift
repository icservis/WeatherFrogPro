import SwiftUI
import WeatherFrogKit

/// The row at the foot of the sheet that never scrolls: the mark of the service with its link, and what is known about
/// official warnings when there are none.
struct WideFoot: View {
    let moment: Moment
    let stage: WideStage
    let palette: Palette
    /// Nothing on the sheet has to scroll.
    let fits: Bool
    let isDayOpen: Bool
    /// The measured width of the mark with its link.
    @Binding var markWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isAway = stage.isPushed || isDayOpen || stage.keyboard > 0
        let isUnderValues = stage.hasMarkUnderValues(fits: fits) && stage.keyboard == 0
        let note = NoWarningWords(
            report: moment.forecast.warnings?.value, checkedAt: moment.warningsCheckedAt, timeZone: moment.timeZone)
        ZStack(alignment: .topLeading) {
            if !moment.hasWarnings, !note.isEmpty {
                noteView(note)
                    .frame(
                        width: max(0, noteWidth(isUnderValues)), height: 44,
                        alignment: isUnderValues ? .leading : .trailing)
                    .offset(x: isUnderValues ? stage.margin : stage.page - stage.margin - noteWidth(false))
                    .opacity(isAway ? 0 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isAway)
                    .accessibilityHidden(isAway)
                    .accessibilitySortPriority(4)
                    // The days reach down to it.
                    .allowsHitTesting(false)
            }
            credit
                .frame(width: isUnderValues ? stage.valuesWidth : nil)
                .fixedSize(horizontal: !isUnderValues, vertical: false)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { markWidth = $0 }
                .frame(height: 44)
                .offset(x: isUnderValues ? stage.valuesX : stage.margin)
                .accessibilitySortPriority(3)
        }
        .frame(width: stage.page, height: 44, alignment: .topLeading)
        // One line under a page that is full. The largest texts have it on the paper of every other page.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var credit: some View {
        WeatherCreditView(credit: moment.credit, isCompact: true, palette: palette, font: .wide(.footnote))
    }

    private func noteWidth(_ isUnderValues: Bool) -> CGFloat {
        isUnderValues
            ? (stage.foldBand?.lowerBound ?? stage.valuesX - 20) - stage.margin
            : stage.page - 2 * stage.margin - markWidth - 28
    }

    /// In one line, or in two where they do not fit.
    private func noteView(_ note: NoWarningWords) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { lines(note) }.fixedSize()
            VStack(alignment: .leading, spacing: 0) { lines(note) }
        }
        .lineLimit(2)
        .foregroundStyle(Color(palette.ink2))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func lines(_ note: NoWarningWords) -> some View {
        if let none = note.none {
            Text(verbatim: none)
                .wideText(.subheadline, weight: .semibold)
                .foregroundStyle(Color(palette.ink))
        }
        if let rest = note.rest { Text(verbatim: rest).wideText(.subheadline) }
    }
}
