import CoreGraphics

/// Where the buttons at the foot of a phone's page stand, in points from the bar's own leading upper corner.
struct FootStand: Sendable, Hashable {
    /// As the system's own bar.
    static let height: CGFloat = 62
    /// To the sides and to the foot of the page.
    static let margin: CGFloat = 21
    /// Places and Chart, each with a word that stands under its sign.
    static let button: CGFloat = 92
    /// Before the first of the two and after the second.
    static let ends: CGFloat = 4
    /// The least air between the two pieces.
    static let gap: CGFloat = 12

    /// From the first piece to the last. On a wider page they stay together in the middle, as in the system's own bar.
    static let widest: CGFloat = 401

    /// That of the page.
    var width: CGFloat

    /// Left free at each side.
    private var side: CGFloat { max(Self.margin, (width - Self.widest) / 2) }

    /// Places and Chart in one piece.
    var pair: CGRect {
        CGRect(x: side, y: 0, width: 2 * (Self.ends + Self.button), height: Self.height)
    }

    /// The search, round.
    var find: CGRect {
        CGRect(
            x: max(pair.maxX + Self.gap, width - side - Self.height), y: 0, width: Self.height, height: Self.height)
    }

    /// What a finger meets, in the order in which it is read.
    var buttons: [CGRect] {
        let first = CGRect(x: pair.minX + Self.ends, y: 0, width: Self.button, height: Self.height)
        return [first, first.offsetBy(dx: Self.button, dy: 0), find]
    }
}
