import CoreGraphics
import WeatherFrogKit

/// The measures of the places at the side of a wide window, beside the page or pushed in from the edge.
///
/// `y` counts from the top of the window, on the list from its first strip.
struct PlacesColumn: Sendable, Hashable {
    /// The list's width and the window's height.
    var size: CGSize
    var isMac = false
    /// What the sensor housing of a phone on its side takes at the beginning. The strips go on under it.
    var lead: CGFloat = 0
    /// What the system writes at the top.
    var safeTop: CGFloat = 0
    /// What the keyboard covers of the window.
    var keyboard: CGFloat = 0
    var strips = 0
    /// Titles of groups on paper. The first one stands on the sky.
    var bands = 0
    /// Rows of words on the low sheet.
    var ways = 3
    /// The map and the road stand there too, as pictures. The strips get no lower for them while there is room.
    var hasTiles = false
    /// Text size over the usual one.
    var scale: CGFloat = 1
    /// As they are drawn: all strips with the titles between them, and the low sheet. Longer words make them higher.
    var stripsHeight: CGFloat?
    var lowHeight: CGFloat?
    /// A pin gets a new name on the low sheet.
    var isRenaming = false

    /// A phone on its side.
    var isLow: Bool { size.height < 480 }

    // MARK: The head

    static let margin: CGFloat = 20
    static let end: CGFloat = 14

    private var top: CGFloat { max(isLow ? 20 : 36, safeTop + 4) }

    /// The button that closes the list. On the Mac it stands in the title row and is pressed further than it is drawn.
    var toggle: CGRect {
        isMac
            ? CGRect(x: size.width - 60, y: 8, width: 44, height: 36)
            : CGRect(x: lead + 16, y: top, width: 44, height: 44)
    }

    var field: CGRect {
        let x: CGFloat = isMac ? 16 : lead + 70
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
        let shared = (room + tilesExtra - bandHeight) / 6
        let own = strips == 0 ? shared : (room - bandHeight * CGFloat(bands)) / CGFloat(strips)
        return max(Self.leastStrip, words + 2 * 9.5, min(shared, own))
    }

    /// From the edge of a strip down to its words and to its number.
    var wordsTop: CGFloat { min(17, ((stripHeight - Self.words * scale) / 2).rounded()) }
    var wordsFoot: CGFloat { wordsTop + Self.words * scale }
    /// The first of these lines.
    var nameHeight: CGFloat { 24 * scale }
    var figureTop: CGFloat { (stripHeight - Self.figureHeight) / 2 + 2 }

    // MARK: The low sheet

    /// Over its first row and under its last. On a phone on its side the second place needs the room more.
    var lowTop: CGFloat { isLow ? 12 : 14 }
    var lowFoot: CGFloat { isLow ? 7 : 22 }
    static let wayHeight: CGFloat = 44

    /// How high a picture is, and the words under it.
    static let tile: (picture: CGFloat, words: CGFloat) = (52, 40)
    static let lowTile: (picture: CGFloat, words: CGFloat) = (26, 26)
    static let tileFoot: CGFloat = 4

    private var tiles: CGFloat {
        guard hasTiles else { return 0 }
        let tile = isLow ? Self.lowTile : Self.tile
        return tile.picture + tile.words + Self.tileFoot
    }
    /// What they need beyond a single row.
    private var tilesExtra: CGFloat { max(0, tiles - Self.wayHeight) }
    private var plannedLow: CGFloat { lowTop + lowFoot + CGFloat(ways) * Self.wayHeight + tiles }

    /// Over the keyboard of a phone on its side there is room for the new name alone, without the head and the list.
    var hasFormAlone: Bool { isLow && isRenaming && keyboard > 0 }

    /// It scrolls, so that one strip stays in sight: on a phone on its side, and where large words in a low window
    /// would leave none. A new name is typed in the same field all the time, so nothing changes under that.
    var hasScrollingFoot: Bool {
        isLow || !isRenaming && keyboard == 0 && edge < first + stripHeight
    }

    /// Where it would begin if it were seen whole.
    private var edge: CGFloat { size.height - keyboard - (lowHeight ?? plannedLow) }

    /// Its edge: at the foot of the window, or right under the last strip.
    var floor: CGFloat {
        let content = stripsHeight ?? stripHeight * CGFloat(strips) + bandHeight * CGFloat(bands)
        if hasFormAlone { return max(safeTop, edge) }
        return min(hasScrollingFoot ? max(edge, first + stripHeight) : edge, first + content)
    }

    /// How far over the window's end the capsule ends that brings back a place: under the buttons of the low sheet
    /// where there is room for it, else over the last strip, which then scrolls free of it.
    func undo(_ height: CGFloat) -> (foot: CGFloat, covers: CGFloat) {
        let free = size.height - keyboard - floor - (lowHeight ?? plannedLow)
        return free >= height + FootStand.margin
            ? (keyboard + FootStand.margin, 0) : (size.height - floor + FootStand.gap, height + FootStand.gap)
    }

    // MARK: Scrolling

    /// The list with the corner of its last strip, which goes on under the low sheet.
    var listHeight: CGFloat { max(0, sight) + PlacesPlan.lap }

    /// What can be seen of the list.
    var sight: CGFloat { floor - first }

    /// Where the list is scrolled to so that a strip can be seen whole, or from its own edge if it is higher than what
    /// can be seen: an edge stands at its top, except at its very end.
    /// - Parameters:
    ///   - strip: from its edge down to the next one.
    ///   - tops: the edges of all strips.
    ///   - scrolled: where the list is now, from which it moves no further than it has to.
    func offset(toShow strip: ClosedRange<CGFloat>, tops: [CGFloat], scrolled: CGFloat = 0) -> CGFloat {
        if strip.lowerBound < scrolled { return max(0, strip.lowerBound) }
        let missing = strip.upperBound - sight
        guard missing > scrolled + 0.5 else { return scrolled }
        let end = max(missing, (stripsHeight ?? .infinity) - sight)
        return min(strip.lowerBound, end, tops.filter { $0 >= missing }.min() ?? missing)
    }

    /// Words are whole or gone: they fade before the head or the low sheet can cut them. Those that are too high for
    /// that stay for as long as they have a third of what can be seen.
    /// - Parameters:
    ///   - words: where they are now, from the list's upper end.
    ///   - top: from the edge of their sheet down to them.
    ///   - sight: what can be seen of the list.
    static func opacity(of words: ClosedRange<CGFloat>, top: CGFloat = 0, sight: CGFloat) -> Double {
        let isWhole = top + words.upperBound - words.lowerBound <= sight
        let seen = min(words.upperBound, sight) - max(words.lowerBound, 0)
        let share = isWhole ? 1 + min(words.lowerBound, sight - words.upperBound) / 4 : (seen - sight / 3) / 4
        return min(1, max(0, share))
    }

    /// The words of a strip, of which the first come as soon as they are whole. The others follow, see
    /// `opacity(ofLine:sight:)`, or a strip that is half covered would be there without a name.
    /// - Parameter first: how high a name is.
    static func opacity(
        of words: ClosedRange<CGFloat>, first: CGFloat, top: CGFloat, sight: CGFloat
    ) -> Double {
        let begin = words.lowerBound...min(words.upperBound, words.lowerBound + first)
        return max(opacity(of: words, top: top, sight: sight), opacity(of: begin, top: top, sight: sight))
    }

    /// A line among such words, or the number beside them, which is gone before the low sheet can cut it.
    static func opacity(ofLine foot: CGFloat, sight: CGFloat) -> Double {
        min(1, max(0, (sight - foot) / 4))
    }

    // MARK: On the sky

    /// Where words and buttons stand on the page's sky. What falls there keeps clear of them.
    /// - Parameter open: the open strip in the window with what lies under the next one, or `nil` while no sky shows
    ///   through it.
    func words(open: CGRect?, hasTitle: Bool) -> [CGRect] {
        var words = [toggle, field]
        let line = size.width - lead - 2 * Self.margin
        if hasTitle { words.append(CGRect(x: lead + Self.margin, y: title, width: line, height: 20)) }
        if let open {
            let top = open.minY + wordsTop
            let end = max(top, open.maxY - PlacesPlan.lap - (stripHeight - wordsFoot))
            // They are gone where they would be cut.
            let shown = Self.opacity(
                of: top - first...end - first, first: nameHeight, top: wordsTop, sight: sight)
            if shown > 0 {
                words.append(CGRect(x: lead + Self.margin, y: top, width: line, height: end - top))
            }
        }
        return words
    }

    // MARK: The answers of the search

    var answersTop: CGFloat { isMac ? 104 : top + 60 }
    /// Large words over the keyboard of a phone on its side: more than one town only without air,
    /// and each on two lines.
    var hasTightAnswers: Bool { isLow && keyboard > 0 && scale > 1 }
    /// The paper ends under the keyboard's round corners.
    var answersHeight: CGFloat { max(0, size.height - max(0, keyboard - 40) - answersTop) }
    /// So that the last answer can be scrolled over the keyboard.
    var answersFoot: CGFloat { keyboard > 0 ? 46 : 24 }

    /// Somebody opened another place. It was not only the next one that came for a place that was removed.
    static func isChosen(_ new: Place.ID?, after old: Place.ID?, among ids: [Place.ID]) -> Bool {
        guard let new, let old, new != old, new != Place.hereID else { return false }
        return old == Place.hereID || ids.contains(old)
    }

    /// The place that an arrow key reaches, from the marked one or else the open one.
    static func next<ID: Equatable>(_ step: Int, from id: ID?, in ids: [ID]) -> ID? {
        guard let id, let index = ids.firstIndex(of: id) else { return step > 0 ? ids.first : ids.last }
        return ids[min(ids.count - 1, max(0, index + step))]
    }
}

/// Return opens a town, but never one that was found for what stood in the field before. It waits for the answer.
struct TownReturn: Sendable, Equatable {
    private var text: String?

    /// - Returns: whether the marked town can be opened at once.
    mutating func press(on text: String, isAnswered: Bool) -> Bool {
        self.text = isAnswered ? nil : text
        return isAnswered
    }

    /// Whoever types on wants something else.
    mutating func type(_ text: String) { if text != self.text { self.text = nil } }

    /// - Returns: whether the best town is to be opened now.
    mutating func answer(to text: String) -> Bool {
        defer { self.text = nil }
        return text == self.text
    }
}
