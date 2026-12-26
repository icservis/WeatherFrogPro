import CoreGraphics

/// Where the hours, the ten days and the values stand on the sheet of a wide window, in points from the upper left
/// corner of what lies under the warnings.
struct SheetPlan: Sendable, Hashable {
    /// What is measured before anything gets its place.
    struct Contents: Sendable, Hashable {
        /// Height of the wind and the values without air between them.
        var now: CGFloat
        /// Width of the note on warnings in one line, `nil` without one.
        var note: CGFloat?
        /// Width of the mark and the link beside each other.
        var mark: CGFloat = 191
    }

    let stage: WideStage
    /// Text size over the usual one.
    let text: CGFloat
    /// The mark stands under the values, so they and the days reach down into its row.
    let isAside: Bool

    /// Upper end of the hours' strip and the room for its line.
    let hoursTop, hoursLine: CGFloat
    /// The ten days: upper end, and height while none is open.
    let daysTop, daysHeight: CGFloat
    /// Height of the wind and the values, and the air between them.
    let nowHeight, nowGap: CGFloat
    /// Where the words of an opened day go.
    let form: DayForm
    /// Height of the whole while no day is open.
    let height: CGFloat

    /// Air between the hours and the days.
    private static let gap: CGFloat = 18
    /// How far the days reach over the margin at either side: their names may be wider than the river.
    static let overhang: CGFloat = 6
    /// Height of a button under an opened day.
    static let button: CGFloat = 44

    init(stage: WideStage, text: CGFloat = 1, contents: Contents, words: DayWidths) {
        self.stage = stage
        self.text = text
        let isWarned = stage.warnings != nil
        // Down to the foot of the window.
        let inside = stage.rest + stage.markHeight
        let spare = inside - (isWarned ? 475 : 504)
        let fold = stage.foldBand
        let total = min(
            stage.page - 2 * stage.margin + 2 * Self.overhang - (fold.map { $0.upperBound - $0.lowerBound } ?? 0),
            10 * stage.dayWidth + 400)

        func form(isAside: Bool) -> DayForm {
            DayForm(
                words, total: total, column: stage.dayWidth, values: stage.valuesWidth, isAside: isAside,
                hasFold: fold != nil, text: text)
        }
        /// What the row takes under the days, and what days and row need under each other.
        func row(isAside: Bool) -> (foot: CGFloat, least: CGFloat) {
            let width: CGFloat = if isAside {
                (fold?.lowerBound ?? (stage.valuesX - 20)) - stage.margin
            } else if let fold {
                stage.page - stage.margin - fold.upperBound
            } else {
                stage.page - 2 * stage.margin - contents.mark - 28
            }
            let foot: CGFloat = if let note = contents.note, note > width.rounded(.down) {
                62 * text
            } else {
                isAside ? (contents.note == nil ? 22 : 48) : 54
            }
            // A day opened in the place of the values needs its room as well.
            let opened = isAside ? form(isAside: true).tallest + stage.markHeight - 4 : 0
            return (foot, max(174 * text + foot, contents.now + stage.markHeight + 2, opened))
        }

        hoursTop = isWarned ? 4 : 33
        var line = 78 + clamp(spare * (spare < 0 ? 1 : 0.4), -18, 100)
        let wantsAside = stage.hasMarkUnderValues(fits: true)
        var plan = row(isAside: wantsAside)
        let over = plan.least - (inside - hoursTop - WideHours.height(line: line, text: text) - Self.gap)
        // A few points: the hours give them.
        if over > 0, over <= 14 { line -= over }
        hoursLine = line
        daysTop = hoursTop + WideHours.height(line: line, text: text) + Self.gap

        let rest = inside - daysTop
        let fits = rest >= plan.least
        if !fits { plan = row(isAside: false) }
        isAside = wantsAside && fits
        let room = fits ? rest : plan.least
        daysHeight = room - plan.foot
        nowHeight = room - stage.markHeight
        nowGap = clamp((nowHeight - contents.now) / (stage.isNarrow ? 4.7 : 3.7), 0, 18)
        // The page reads from the height whether everything fits, and puts the mark into a row of its own if not.
        height = fits ? stage.rest : max(daysTop + daysHeight + 2, stage.rest + 1)
        self.form = form(isAside: isAside)
    }

    /// The ten days and the whole sheet while a day is open. In the place of the values nothing grows.
    ///
    /// - Parameters:
    ///   - top: where the river begins.
    ///   - hasButton: the way to the hours stands under the day.
    func opened(river top: CGFloat, hasButton: Bool) -> (days: CGFloat, height: CGFloat) {
        guard !isAside else { return (nowHeight, height) }
        let button: CGFloat = hasButton ? Self.button : 6
        let least = top + 84 * text
        let days = max(least, stage.rest - daysTop - button + 4)
        let fits = days > least || daysTop + days + button - 4 <= stage.rest
        return (days, fits ? stage.rest : daysTop + days + button + 2)
    }
}

func clamp(_ value: CGFloat, _ least: CGFloat, _ most: CGFloat) -> CGFloat {
    min(most, max(least, value))
}
