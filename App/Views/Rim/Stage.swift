import CoreGraphics

/// The room beside a page that the window keeps for the camera and the clock.
struct PageSides: Sendable, Hashable {
    var leading: CGFloat = 0
    var trailing: CGFloat = 0

    var width: CGFloat { leading + trailing }
    var isEmpty: Bool { width == 0 }
    /// The two in a language that runs the other way.
    var mirrored: PageSides { PageSides(leading: trailing, trailing: leading) }

    static func + (sides: PageSides, more: CGFloat) -> PageSides {
        PageSides(leading: sides.leading + more, trailing: sides.trailing + more)
    }

    func atLeast(_ least: CGFloat) -> PageSides {
        PageSides(leading: max(leading, least), trailing: max(trailing, least))
    }
}

/// The distances of a page, in points from the top of the screen.
struct Stage: Sendable, Hashable {
    var size: CGSize
    var safeTop: CGFloat
    var sides = PageSides()
    /// Measured height of the words over the number, and of the place's name alone.
    var header: CGFloat = 82
    var title: CGFloat = 26
    /// An accessibility text size.
    var hasLargeText = false
    /// Height of the number as it is drawn. A long one is lower, and the rim comes up with it, so there is
    /// never a gap over it.
    var figure = Self.figureHeight
    /// How much lower the rim stands than the words and the number ask: on a page without weather, and on its
    /// way from one.
    var lowered: CGFloat = 0
    /// How large the number may get while the page is pulled down.
    var stretch: CGFloat = 1.06
    /// The frog's width and left side where they are not the usual.
    var frogWidth: CGFloat?
    var frogLeft: CGFloat?

    static let figureHeight: CGFloat = 188
    static let margin: CGFloat = 20
    /// The least room over the first line, where the window keeps none.
    static let leastTop: CGFloat = 16

    var headerTop: CGFloat { safeTop + 4 }

    /// The most the number may take. Nothing here depends on how high it gets, so it can be fitted first.
    var figureRoom: CGFloat { hasLargeText ? 132 : Self.figureHeight }
    /// Air between the words and the number.
    var figureGap: CGFloat { hasLargeText ? 18 : 25.5 }
    /// Air between the number and the rim.
    var foot: CGFloat { hasLargeText ? 30 : 46 }

    /// The upper edge of the sheet, at rest and once it is pinned under the header.
    var rim: CGFloat { headerTop + header + figureGap + min(figure, figureRoom) + foot + lowered }
    var pin: CGFloat { safeTop + max(26, title) + 9 + dockedTop }
    var travel: CGFloat { rim - pin }

    /// The radius of the sheet's upper corners, and how high the sky is, to show beside them.
    static let corner: CGFloat = 40
    var skyHeight: CGFloat { rim + 60 }
    /// With room beside the page the sky goes on there and down beside the sheet.
    var sky: CGSize {
        sides.isEmpty
            ? CGSize(width: size.width, height: skyHeight)
            : CGSize(width: size.width + sides.width, height: size.height)
    }

    /// How far the edge of a sheet has gone down at `x`, beside its round corners.
    static func edge(at x: CGFloat, width: CGFloat) -> CGFloat {
        let inside = min(corner, max(0, corner - x, x - (width - corner)))
        return corner - (corner * corner - inside * inside).squareRoot()
    }

    /// The least height of what is scrolled. With less the rim could not reach its pin.
    var pageHeight: CGFloat { size.height + travel }

    /// Room for the number, up to 12 pt before the edge. Beside the largest texts the frog needs the
    /// right side.
    var line: CGFloat { hasLargeText ? size.width - 40 - 160 : size.width - 32 }

    /// The docked number: its height beside a name of the usual size, with which it grows, and its foot and
    /// cap line, up from the pinned rim.
    static let dockedHeight: CGFloat = 21
    static let dockedFoot: CGFloat = 12
    var dockedTop: CGFloat { Self.dockedFoot + Self.dockedHeight * max(26, title) / 26 }

    // MARK: The frog

    /// His picture, and how far below its top the chin rests.
    static let frogPicture = CGSize(width: 424, height: 128)
    static let frogChin: CGFloat = 93.5
    /// How far his eyes reach over the rim, of his width.
    static let frogEyes: CGFloat = 0.21
    /// His size once the rim is pinned.
    static let frogPinned: CGFloat = 0.72
    private static let frogFull: CGFloat = 320

    /// Beside the largest texts he is small from the start.
    var frogSize: CGSize {
        let width = frogWidth ?? (hasLargeText ? Self.frogFull * Self.frogPinned : Self.frogFull)
        return CGSize(width: width, height: width * Self.frogPicture.height / Self.frogPicture.width)
    }
    /// On the narrowest screens he has no air at his right, or his left hand would be cut off.
    var frogX: CGFloat {
        frogLeft ?? (hasLargeText ? size.width - frogSize.width - 12 : max(0, size.width - 340))
    }

    /// What stays free for the name beside the pinned frog: up to his eye.
    var nameRoom: CGFloat { size.width - 12 - Self.frogFull * Self.frogPinned * 0.77 - 28 }
}
