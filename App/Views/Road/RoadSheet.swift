import SwiftUI
import WeatherFrogKit

/// What lies on the sheet of a drive: the stop that is read, the sentence, the line of the drive that unfolds, when one
/// leaves, and the credit.
struct RoadSheet: View {
    let drive: RoadDrive
    let now: Date
    let stage: RoadStage
    /// In every frame.
    let opening: RoadOpening
    let credit: CreditModel.Credit
    let palette: Palette
    let actions: RoadActions
    let pull: RoadPull
    /// From the edge to the end of the credit, without the line of the drive.
    let measured: (CGFloat) -> Void

    /// Over the line of the drive and under it. They do not change while it unfolds.
    @State private var upper: CGFloat = 0
    @State private var leaveHeight: CGFloat = 0
    @State private var creditHeight: CGFloat = 0
    @State private var hold = RoadHold()
    @State private var position = ScrollPosition()
    @Environment(\.weatherFormat) private var format
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let scrolls = stage.scrolls(content, opening)
        // The credit stays in sight with the weather. Only the largest text needs its room.
        let keepsCredit = !typeSize.isAccessibilitySize
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    head.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { upper = $0 }
                    line(stage.unfolded(opening))
                    RoadLeave(drive: drive, now: now, palette: palette, leave: actions.leave)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { leaveHeight = $0 }
                    if !keepsCredit { foot.padding(.bottom, stage.safeBottom) }
                }
                .padding(.horizontal, Stage.margin)
            }
            .scrollPosition($position)
            .scrollDisabled(!scrolls)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .plainScrollEdge()
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top <= 0.5 } action: {
                hold.isAtTop = $1
            }
            // Over the credit, or over the home bar, so that no line is cut in it.
            .mask { RoadRunOut(foot: !scrolls ? 0 : keepsCredit ? 12 : stage.isLow ? stage.safeBottom : 0) }
            .frame(maxHeight: keepsCredit && isMeasured ? stage.height(content, opening) - creditHeight : .infinity)
            if keepsCredit { foot.padding(.horizontal, Stage.margin).padding(.bottom, stage.safeBottom) }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topLeading) {
            if stage.travel > 0 {
                RoadGrabber(isUp: opening.open > 0.5, palette: palette) {
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) { position.scrollTo(edge: .top) }
                    pull.toggle()
                }
                .accessibilitySortPriority(1)
            }
        }
        .accessibilityElement(children: .contain)
        .contentShape(.rect)
        .pulls(SheetPull { [stage, opening, hold] _ in
            stage.ways(open: opening.open, isAtTop: hold.isAtTop)
        } changed: { points in
            pull.moved(points, opening)
        } ended: { _, speed in
            pull.ended(speed)
        })
        .onChange(of: content) { if isMeasured { measured(content) } }
    }

    private var content: CGFloat { upper + RoadStage.foldedRoom + leaveHeight + creditHeight }
    private var isMeasured: Bool { upper > 0 && leaveHeight > 0 && creditHeight > 0 }

    @ViewBuilder private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let stop = drive.stops.first(where: { $0.id == drive.read }) {
                RoadNow(
                    words: RoadWords(stop, of: drive, format: format), palette: palette,
                    hasLargeText: typeSize.isAccessibilitySize)
                    .equatable()
                    .modifier(RoadSpoken())
            }
            RoadSentence(report: RoadReport(drive), palette: palette, askAgain: actions.askAgain)
                .padding(.top, 16)
            RoadWarnings(
                warnings: drive.warnings, isRenewing: drive.isRenewingWarnings, stops: drive.stops, palette: palette)
        }
        .padding(.top, 34)
    }

    /// The line is cut, not squeezed, while it unfolds. Put away it is not there at all, and nothing is painted for it.
    private func line(_ open: CGFloat) -> some View {
        Color.clear
            .frame(width: stage.sheet.width, height: stage.shownLine(open: open))
            .overlay(alignment: .top) {
                if open > 0 {
                    RoadBand(
                        drive: drive, size: CGSize(width: stage.sheet.width, height: stage.band), palette: palette,
                        read: actions.read)
                        .padding(.top, RoadStage.bandTop)
                        .transition(.identity)
                }
            }
            .clipped()
            .overlay {
                // The line lies on that of the sheet's own sides.
                if let outline = palette.outline {
                    HStack {
                        Color(outline).frame(width: 1.5)
                        Spacer()
                        Color(outline).frame(width: 1.5)
                    }
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                }
            }
            .frame(height: stage.room(open: open), alignment: .top)
            .contentShape(.rect)
            .padding(.horizontal, -Stage.margin)
    }

    private var foot: some View {
        WeatherCreditView(credit: credit, isCompact: true, palette: palette, font: .road(.footnote))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { creditHeight = $0 }
    }
}

/// Hides what has scrolled up under the grabber and the hands of the frog, or down under the credit.
private struct RoadRunOut: View {
    /// How high the room is there in which it goes out.
    let foot: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 16)
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: foot)
        }
    }
}
