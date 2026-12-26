import CoreGraphics
import WeatherFrogKit

/// The measures of the places at the side of a wide window, beside the page or pushed in from the edge.
///
/// `y` counts from the top of the window, on the list from its first strip.
struct PlacesColumn: Sendable, Hashable {
    /// The list's width and the window's height.
    var size: CGSize
    var isMac = false
    /// What the system writes at the top.
    var safeTop: CGFloat = 0
    /// What the keyboard covers of the window.
    var keyboard: CGFloat = 0
    var strips = 0
    /// Titles of groups on paper. The first one stands on the sky.
    var bands = 0
    /// Buttons on the low sheet.
    var ways = 3
    /// Text size over the usual one.
    var scale: CGFloat = 1
    /// As they are drawn: all strips with the titles between them, and the low sheet. Longer words make them higher.
    var stripsHeight: CGFloat?
    var lowHeight: CGFloat?

    // MARK: The head

    static let margin: CGFloat = 20
    private static let end: CGFloat = 14

    private var top: CGFloat { max(36, safeTop + 4) }

    /// The button that closes the list. On the Mac it stands in the title row and is pressed further than it is drawn.
    var toggle: CGRect {
        isMac
            ? CGRect(x: size.width - 60, y: 8, width: 44, height: 36)
            : CGRect(x: 16, y: top, width: 44, height: 44)
    }

    var field: CGRect {
        let x: CGFloat = isMac ? 16 : 70
        return CGRect(x: x, y: isMac ? 54 : top, width: size.width - x - Self.end, height: isMac ? 36 : 44)
    }

    /// The title of the first group.
    var title: CGFloat { first - 30 }

    // MARK: The strips

    /// The edge of the first strip.
    var first: CGFloat { isMac ? 132 : top + 86 }

    static let leastStrip: CGFloat = 64
    static let figureHeight: CGFloat = 33
    /// A name and a line under it.
    private static let words: CGFloat = 45

    /// What can be seen of a sheet with the title of a group, and how far that stands under its edge.
    var bandHeight: CGFloat { 42 + 20 * (scale - 1) }
    static let bandTop: CGFloat = 14

    /// Six places share the column, and no strip is ever higher than then. More of them move closer, and scroll once
    /// their words would touch.
    var stripHeight: CGFloat {
        let words = Self.words * scale
        let room = size.height - first - plannedLow
        let shared = (room - bandHeight) / 6
        let own = strips == 0 ? shared : (room - bandHeight * CGFloat(bands)) / CGFloat(strips)
        return max(Self.leastStrip, words + 2 * 9.5, min(shared, own))
    }

    /// From the edge of a strip down to its words and to its number.
    var wordsTop: CGFloat { min(17, ((stripHeight - Self.words * scale) / 2).rounded()) }
    var wordsFoot: CGFloat { wordsTop + Self.words * scale }
    var figureTop: CGFloat { (stripHeight - Self.figureHeight) / 2 + 2 }

    // MARK: The low sheet

    static let lowTop: CGFloat = 14
    static let lowFoot: CGFloat = 22
    static let wayHeight: CGFloat = 44

    private var plannedLow: CGFloat { Self.lowTop + Self.lowFoot + CGFloat(ways) * Self.wayHeight }

    /// Its edge: at the foot of the window, or right under the last strip.
    var floor: CGFloat {
        let content = stripsHeight ?? stripHeight * CGFloat(strips) + bandHeight * CGFloat(bands)
        return min(size.height - keyboard - (lowHeight ?? plannedLow), first + content)
    }

    // MARK: Scrolling

    /// The list with the corner of its last strip, which goes on under the low sheet.
    var listHeight: CGFloat { max(0, sight) + PlacesPlan.lap }

    /// What can be seen of the list.
    var sight: CGFloat { floor - first }

    /// Where the list is scrolled to so that a strip can be seen whole: an edge stands at its top, except at its very
    /// end.
    /// - Parameters:
    ///   - strip: from its edge down to the next one.
    ///   - tops: the edges of all strips.
    ///   - scrolled: where the list is now, from which it moves no further than it has to.
    func offset(toShow strip: ClosedRange<CGFloat>, tops: [CGFloat], scrolled: CGFloat = 0) -> CGFloat {
        if strip.lowerBound < scrolled { return max(0, strip.lowerBound) }
        let missing = strip.upperBound - sight
        guard missing > scrolled + 0.5 else { return scrolled }
        let end = max(missing, (stripsHeight ?? .infinity) - sight)
        return min(end, tops.filter { $0 >= missing }.min() ?? missing)
    }

    /// Words are whole or gone: they fade before the head or the low sheet can cut them.
    /// - Parameters:
    ///   - words: where they are now, from the list's upper end.
    ///   - sight: what can be seen of the list.
    static func opacity(of words: ClosedRange<CGFloat>, sight: CGFloat) -> Double {
        min(1, max(0, 1 + min(words.lowerBound, sight - words.upperBound) / 4))
    }

    // MARK: The answers of the search

    var answersTop: CGFloat { isMac ? 104 : top + 60 }
    /// The paper ends under the keyboard's round corners.
    var answersHeight: CGFloat { max(0, size.height - max(0, keyboard - 40) - answersTop) }
    /// So that the last answer can be scrolled over the keyboard.
    var answersFoot: CGFloat { keyboard > 0 ? 46 : 24 }

    /// The button is blue while the list is open, except on a sky that is too dark for it under light glass.
    static func isToggleBlue(under sky: PageSky, isDark: Bool) -> Bool {
        guard !isDark, case .weather(let backdrop) = sky else { return isDark }
        return switch backdrop {
        case .sun, .heat, .cloud: true
        case .rain, .night, .frost: false
        }
    }

    /// The place that an arrow key reaches, from the marked one or else the open one.
    static func next<ID: Equatable>(_ step: Int, from id: ID?, in ids: [ID]) -> ID? {
        guard let id, let index = ids.firstIndex(of: id) else { return step > 0 ? ids.first : ids.last }
        return ids[min(ids.count - 1, max(0, index + step))]
    }
}
