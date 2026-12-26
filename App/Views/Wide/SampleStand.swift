import CoreGraphics

/// Where sample weather says so on a wide page.
struct SampleStand: Sendable, Equatable {
    /// The label's upper left corner on the page.
    let x, y: CGFloat

    /// - Parameters:
    ///   - label: its width.
    ///   - mark: how much the mark of the service and the link beside it take. `nil` without weather.
    ///   - hasPlaces: a list beside the page shows weather too, and leaves it to the page to say so.
    /// - Returns: `nil` where no weather can be seen.
    init?(on stage: WideStage, label: CGFloat, mark: CGFloat?, hasPlaces: Bool) {
        guard mark != nil || hasPlaces && (stage.hasPlacesOpen || stage.isPushed) else { return nil }
        let start = stage.margin - 4
        guard stage.isPushed else {
            (x, y) = (start, stage.rim - 6)
            return
        }
        // The frog's hands need the edge of the sheet there. So it stands behind the mark, or else where it fits.
        let behind = mark.map { stage.margin + $0 + 24 } ?? start
        (x, y) = behind + label <= stage.sight + 8 ? (behind, stage.markTop + 8) : (start, Self.beside(stage))
    }

    private static let height: CGFloat = 28

    /// Over the name in a Mac's title row. An iPad has its clock there, so it stands under the words, and where that is
    /// the frog's place over the last rows, as on a phone.
    private static func beside(_ stage: WideStage) -> CGFloat {
        if stage.isMac { return stage.wordsTop - 36 }
        let under = stage.wordsFoot + 10
        return under + height <= stage.frogTop ? under : stage.markTop - 4 - height
    }
}
