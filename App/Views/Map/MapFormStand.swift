import CoreGraphics

/// Where the form under the map stands. The map itself never moves for it.
struct MapFormStand: Hashable {
    /// How high the form is as drawn, before it has been measured.
    static let usualHeight: CGFloat = 272
    /// The credit and the air around it, which may go behind the keyboard.
    static let foot: CGFloat = 74
    /// The sheet's title on one line, and its round button.
    static let head: CGFloat = 84
    /// Between Apple's mark and the form.
    static let air: CGFloat = 9
    /// What the largest text leaves of the map under the title, for a pin and Apple's mark. MapKit drops the mark
    /// where less than about 100 is free of padding.
    private static let leastMap: CGFloat = 120

    /// Of the map, from below, whatever the keyboard does.
    let covered: CGFloat
    let height: CGFloat
    /// How far it has gone up for the keyboard.
    let lift: CGFloat
    private let sheet: CGFloat
    private let head: CGFloat

    /// - Parameters:
    ///   - content: how high the form would like to be.
    ///   - sheet: the height of the sheet.
    ///   - head: how far its title reaches down, which has several lines in large text.
    init(content: CGFloat, sheet: CGFloat, keyboard: CGFloat, head: CGFloat = Self.head, hasLargeText: Bool) {
        (self.sheet, self.head) = (sheet, head)
        let most = hasLargeText ? max(sheet / 3, sheet - head - Self.leastMap) : sheet
        covered = min(content, sheet * 2 / 3, most)
        guard keyboard > 0 else {
            (height, lift) = (covered, 0)
            return
        }
        // A title that reaches further down goes while a name is typed, see `isOverTitle`.
        let free = max(0, sheet - keyboard - Self.head)
        if hasLargeText {
            // It scrolls, so all of it has to end over the keyboard.
            (height, lift) = (min(covered, free), keyboard)
        } else {
            // On a low screen the buttons go behind the keyboard too, rather than the field under the title.
            (height, lift) = (covered, max(0, min(keyboard - Self.foot, sheet - Self.head - covered)))
        }
    }

    /// The form has gone up over the last lines of the title.
    var isOverTitle: Bool { lift > 0 && sheet - lift - height < head }

    /// Of what the title and the form leave free, which is where the map was opened.
    func middle(width: CGFloat) -> CGPoint {
        CGPoint(x: width / 2, y: (head + sheet - covered - Self.air) / 2)
    }

    /// With its legal text, which is longest in Czech.
    func applesMark(width: CGFloat, isRightToLeft: Bool) -> CGRect {
        CGRect(x: isRightToLeft ? width - 118 : 16, y: sheet - covered - 34, width: 102, height: 20)
    }

    func roundButton(width: CGFloat, isRightToLeft: Bool) -> CGRect {
        CGRect(x: isRightToLeft ? 16 : width - 60, y: sheet - covered - 56, width: 44, height: 44)
    }
}
