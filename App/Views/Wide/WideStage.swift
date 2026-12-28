import CoreGraphics

/// The measures of a page in a wide window: on an iPad, a Mac and an open iPhone Duo.
///
/// `x` counts from the page's own edge, which stands `origin` from the window's, `y` from the top of the window.
/// In a language that runs from the right all of it is mirrored.
struct WideStage: Sendable, Hashable {
    /// The whole window, with everything the system lays over it.
    var size: CGSize
    /// The places stand beside the page. In the column layout they push it aside instead, see `isPushed`.
    var hasPlacesOpen: Bool
    var isMac: Bool
    /// What the system's bar at the side of an iPhone Duo takes. The sheet goes on under it.
    var bar: CGFloat = 0
    /// What the sensor housing or the round corners of a phone on its side take at the window's beginning. At its end
    /// that is the `bar`.
    var lead: CGFloat = 0
    /// What the system writes at the top.
    var safeTop: CGFloat = 0
    /// How much of the warnings can be seen: from the rim to the paper of the forecast, which lies over their
    /// foot. `nil` without one.
    var warnings: CGFloat?
    /// Where the words on the sky end, measured.
    var wordsFoot: CGFloat = 0
    /// How far on the page those reach that stand beside the frog's eyes.
    var wordsEnd: CGFloat = 0
    /// Snow lies on the rim.
    var hasSnow = false
    /// An accessibility text size.
    var hasLargeText = false
    /// The middle of an upright fold, from the window's edge. Nothing that is read stands on it.
    var fold: CGFloat?
    /// The places have come in and moved the page aside.
    var isPushed = false
    /// The ways to a place stand once in a window: on a page without a place, or in the list that hides most of it.
    var hasWaysOnPage: Bool { !isPushed }
    /// - Parameter isSearchingHere: the page beside the list looks for a place.
    func hasWaysInList(isSearchingHere: Bool) -> Bool { !(isSearchingHere && hasPlacesOpen) }
    /// What the keyboard covers of the window. The page keeps its measures, only the row with the mark comes up.
    var keyboard: CGFloat = 0

    /// A phone on its side, where the page tells what there is instead of the chart.
    var isLow: Bool { size.height < 480 }

    // MARK: The places

    static let placesGap: CGFloat = 14
    private static let usualPlaces: CGFloat = 288

    /// Half open the list takes one half and the page the other. With the largest texts it takes the window.
    var placesWidth: CGFloat {
        if hasLargeText { return size.width }
        guard let fold, isPushed else { return Self.usualPlaces + lead }
        return (fold - Self.placesGap / 2).rounded(.down)
    }

    /// Where the page begins in the window, and how far it moves aside for the list.
    var origin: CGFloat { hasPlacesOpen ? placesWidth + Self.placesGap : 0 }
    var push: CGFloat { isPushed ? placesWidth + Self.placesGap : 0 }

    // MARK: The page

    /// The sheet, and what of it nothing covers.
    var sheetWidth: CGFloat { size.width - origin }
    var page: CGFloat { sheetWidth - bar }
    var height: CGFloat { size.height }

    var isNarrow: Bool { page < 828 }
    var margin: CGFloat { isNarrow ? 28 : 32 }
    /// Where the words begin: clear of the window's own beginning, unless the list has that.
    var start: CGFloat { inset + margin }
    private var inset: CGFloat { hasPlacesOpen || isPushed ? 0 : lead }

    /// The page ends here for the eye when the list has moved a part of it out of the window.
    var sight: CGFloat { isPushed ? size.width - push - bar - 16 : page }

    /// The band around the fold that stays free, from its start to its end on the page.
    var foldBand: ClosedRange<CGFloat>? {
        guard let fold, !isPushed else { return nil }
        return (fold - origin - 20)...(fold - origin + 20)
    }

    // MARK: The sky

    /// Under the buttons of a Mac's window, unless those stand over the places.
    var wordsTop: CGFloat { isMac ? (hasPlacesOpen ? 36 : 58) : max(isLow ? 20 : 36, safeTop + 4) }
    /// The words' column, and how far from it the number begins.
    var wordsWidth: CGFloat {
        let usual: CGFloat = isNarrow ? 240 : 268
        return hasLargeText ? max(usual, min(420, page * (isLow ? 0.6 : 0.44))) : usual
    }
    var wordsGap: CGFloat {
        if !isNarrow || hasLargeText { 36 } else if warnings != nil { 22 } else { 0 }
    }

    /// The upper edge of the sheet. More warnings bring it up, words that need the room take it down.
    var rim: CGFloat {
        let share, need: CGFloat
        if let warnings {
            share = isNarrow ? 0.315 : 0.325
            need = 475 + warnings
        } else {
            share = 0.396
            need = 504
        }
        // On the lowest phones the three ways to a place need the room.
        let least = isLow ? min(170, height - 220) : 200
        return max(least, wordsFoot + (hasSnow ? 22 : 14), min(height * share, height - need)).rounded()
    }

    // MARK: The frog

    var frogWidth: CGFloat {
        let most: CGFloat = if !isNarrow { 380 } else if warnings == nil { 350 } else { 320 }
        let usual = min((rim * 1.3).rounded(), most)
        guard isLow, isPushed else { return usual }
        // Beside the list of the lowest phones he is smaller rather than cut by the window's end.
        return min(usual, max(96, (sight + 8 - wordsEnd - 10) / (1 - Self.eyes)).rounded())
    }
    /// How far from his picture's side his face begins, and how high it is over the rim.
    private static let eyes: CGFloat = 0.22
    var frogSize: CGSize {
        CGSize(width: frogWidth, height: frogWidth * Stage.frogPicture.height / Stage.frogPicture.width)
    }
    /// The top of his picture when his chin lies on the rim.
    var frogTop: CGFloat { rim - Stage.frogChin * frogWidth / Stage.frogPicture.width }
    /// What his hands keep from the page's ends.
    var frogEdge: CGFloat { isNarrow ? 30 : 44 }

    /// Where he stands when his face would like to begin at `x`. Moved aside with the page he comes along the rim
    /// until he can be seen whole, but not over the words.
    func frog(at x: CGFloat, beside words: [CGRect]) -> CGFloat {
        let first = max(inset + frogEdge, foldBand?.upperBound ?? 0)
        let place = max(first, min(x, page - frogEdge - frogWidth))
        guard isPushed else { return place }
        let eyes = Self.eyes * frogWidth
        let beside = words.filter { $0.maxY > rim - eyes }.map(\.maxX).max() ?? 0
        return min(place, max(size.width - push - bar - 20 - frogWidth, beside + 10 - eyes))
    }

    // MARK: The sheet

    /// The row with the mark of the service, from the foot of the window. On an iPad and an iPhone it is clear
    /// of the system's bar there. The words in it are 44 high.
    var markHeight: CGFloat { isMac ? 48 : 54 }
    var markTop: CGFloat { height - keyboard - markHeight }

    /// The room between the rim and that row, which scrolls when it is too low for what is in it.
    var inside: CGFloat { max(0, height - markHeight - rim) }
    /// What of it is over the keyboard.
    var clear: CGFloat { max(0, markTop - rim) }

    /// Where the rows of a page without weather begin under the rim: clear of the frog's hands, or beside them.
    var rowsTop: CGFloat { isLow ? 34 : SceneLayout.rowsTop }

    /// The least height of what lies under the warnings: hours, ten days and the values.
    var rest: CGFloat { max(0, inside - (warnings ?? 0)) }

    /// Ten equal columns, and beside them wind and values.
    var dayWidth: CGFloat {
        let free = page - 2 * margin - (foldBand == nil ? 0 : 40)
        return isNarrow ? min(60, max(45, (free - 194) / 10)) : min(76, max(47, (free - 294) / 10))
    }
    var daysX: CGFloat { margin - 6 }
    var valuesX: CGFloat { daysX + 10 * dayWidth + (foldBand == nil ? 0 : 40) + (isNarrow ? 22 : 30) }
    var valuesWidth: CGFloat { page - margin - valuesX }

    /// The mark stands under the values, and the note on warnings under the ten days. Otherwise the mark comes
    /// first and the row takes the whole width.
    /// - Parameter fits: nothing on the sheet has to scroll while no day is open.
    func hasMarkUnderValues(fits: Bool) -> Bool { fits && !isNarrow && !isPushed && !hasLargeText }

    // MARK: The buttons

    var buttonSize: CGSize { CGSize(width: isMac ? 44 : 48, height: 44) }
    /// Drawn lower on the Mac, in its title row, than they can be pressed.
    var capsuleHeight: CGFloat { isMac ? 36 : 44 }
    var capsuleTop: CGFloat { isMac ? 8 : wordsTop }
    /// From the page's end.
    var capsuleMargin: CGFloat { isNarrow ? 22 : 28 }
    /// A single button is round.
    func capsuleWidth(_ count: Int) -> CGFloat {
        count == 1 ? 44 : CGFloat(count) * buttonSize.width + 12
    }
}
