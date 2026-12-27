import CoreGraphics

/// Where a page's frog holds its edge: his left side, his width and the edge under his chin.
struct FrogStand: Sendable, Hashable {
    var x: CGFloat
    var rim: CGFloat
    var width: CGFloat

    /// From the left side of the window to where a page of some width begins, which may be on the right.
    func onPage(_ page: CGFloat, beside sides: PageSides, isMirrored: Bool) -> FrogStand {
        let x = isMirrored ? page + sides.trailing - x - width : x - sides.leading
        return FrogStand(x: x, rim: rim, width: width)
    }
}

/// Where a raised sheet, its frog and the shade under it stand while it comes and goes. The frog stays on the
/// edge of the page until the sheet reaches him, which then picks him up.
struct SheetMotion: Sendable, Hashable {
    let size: CGSize
    /// The sheet's upper edge once it is up.
    let rim: CGFloat
    /// The frog on the page below, or `nil` when it has none.
    let page: FrogStand?

    /// The room over a sheet's edge that the page below keeps.
    static let usualRim: CGFloat = 150
    /// Of the height of the window, so that a low one leaves enough for the sheet.
    private static let mostSky: CGFloat = 0.4
    /// How far a scrolled page hides under its title: gone at the first, whole at the second.
    static let fade: ClosedRange<CGFloat> = 74...90

    init(size: CGSize, rim asked: CGFloat = usualRim, page: FrogStand? = nil) {
        self.size = size
        self.page = page
        var rim = min(asked, size.height * Self.mostSky)
        // Rather a little higher than a frog who is left behind just over the sheet.
        if asked == Self.usualRim, let page, page.rim > 104 { rim = min(rim, page.rim) }
        self.rim = rim
    }

    /// A sheet that ends below the page's frog leaves him there.
    var hasFrog: Bool { page.map { $0.rim >= rim - 1 } ?? true }

    /// The upper edge, from out of sight at 0 to its place at 1.
    func top(_ rise: CGFloat, pulled: CGFloat = 0) -> CGFloat {
        let floor = size.height + 30
        return floor + (rim - floor) * rise + pulled
    }

    func shade(_ rise: CGFloat, pulled: CGFloat = 0) -> Double {
        let way = size.height + 30 - rim
        return min(1, max(0, rise * (1 - pulled / way)))
    }

    private var end: FrogStand {
        FrogStand(x: size.width - Self.frogWidth - 12, rim: rim, width: Self.frogWidth)
    }
    static let frogWidth: CGFloat = 230

    func frog(_ rise: CGFloat, pulled: CGFloat = 0) -> FrogStand {
        let top = top(rise, pulled: pulled)
        guard let page else { return FrogStand(x: end.x, rim: top, width: end.width) }
        let way = page.rim - rim
        let share = way > 1 ? min(1, max(0, (page.rim - top) / way)) : min(1, max(0, rise))
        return FrogStand(
            x: page.x + (end.x - page.x) * share, rim: min(page.rim, top),
            width: page.width + (end.width - page.width) * share)
    }

    /// Whether his shadow falls on the sheet: not before it has come up to his hands.
    func hasShadow(_ rise: CGFloat, pulled: CGFloat = 0) -> Bool {
        page.map { top(rise, pulled: pulled) <= $0.rim + 20 } ?? true
    }

    /// Whether a pull may begin at a height in the window, when only so much of the sheet takes one.
    func canPull(from height: CGFloat, depth: CGFloat) -> Bool { height <= rim + depth }

    /// Whether a finger that let go after some points, at some points a second, meant to close the sheet.
    func closes(pulled: CGFloat, speed: CGFloat) -> Bool {
        // Back up again, it changed its mind.
        guard pulled > 0, speed > -100 else { return false }
        return pulled + speed * 0.2 > (size.height - rim) / 3
    }
}
