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
    private static let leastRoom: CGFloat = 100
    /// The same over the keyboard of a wide window, with a little to spare.
    private static let leastSeen: CGFloat = 112

    /// Of the map, from below, whatever the keyboard does.
    let covered: CGFloat
    let height: CGFloat
    /// How far it has gone up for the keyboard.
    let lift: CGFloat
    /// How far Apple's mark goes up with it, or over the keyboard. Where nothing is seen of the map it stays.
    let rise: CGFloat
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
            (height, lift, rise) = (covered, 0, 0)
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
        rise = Self.rise(height + lift - covered, over: covered, in: sheet - head)
    }

    private static func rise(_ rise: CGFloat, over covered: CGFloat, in map: CGFloat) -> CGFloat {
        map - covered - rise < 40 ? 0 : max(0, rise)
    }

    /// Kept free of the map from above: the title, but for what MapKit needs to draw its mark.
    var top: CGFloat { rise > 0 ? max(Self.air, min(head, sheet - covered - rise - Self.air - Self.leastRoom)) : head }

    /// Of the room that the map is left, from above.
    var roomMiddle: CGFloat { (top + sheet - covered - rise - Self.air) / 2 }

    /// Over the foot of a wide window's map, whose title stands on the sky. The panel is as high from the start as it
    /// stays: if it came with the pin, the map would shrink under the finger.
    init(content: CGFloat, map: WideMapStage, keyboard: CGFloat) {
        (sheet, head) = (map.sheet, Self.air)
        guard !map.isBeside else {
            covered = WideMapStage.foot
            (height, lift) = (max(0, sheet - keyboard), keyboard)
            rise = Self.rise(keyboard - covered, over: covered, in: sheet - head)
            return
        }
        covered = map.hasRows
            ? map.panelHeight
            : min(content, map.stage.height / 2, max(sheet / 3, sheet - Self.air - Self.leastMap))
        let free = max(0, sheet - keyboard)
        // Of the map, between its margins, over a form as high as it is drawn.
        let seen = free - covered - 2 * Self.air
        if keyboard <= 0 || seen >= Self.leastSeen {
            // All of it stands on the keyboard, with the credit.
            (height, lift) = (covered, keyboard)
        } else if map.hasRows, keyboard > Self.foot, seen + Self.foot >= Self.leastSeen {
            (height, lift) = (covered, keyboard - Self.foot)
        } else {
            // Either the map is seen with Apple's mark, or nothing of it. What has no room scrolls.
            (height, lift) = (free, keyboard)
        }
        rise = Self.rise(height + lift - covered, over: covered, in: sheet - head)
    }

    /// The form has gone up over the last lines of the title.
    var isOverTitle: Bool { lift > 0 && sheet - lift - height < head }

    /// Of what the title and the form leave free, which is where the map was opened.
    /// - Parameters:
    ///   - lead: what a phone on its side keeps free at the beginning.
    ///   - bar: what the system's bar at the end of an iPhone Duo's window covers, or a form beside the map.
    func middle(width: CGFloat, lead: CGFloat = 0, bar: CGFloat = 0, isRightToLeft: Bool = false) -> CGPoint {
        CGPoint(x: (width + (isRightToLeft ? bar - lead : lead - bar)) / 2, y: (head + sheet - covered - Self.air) / 2)
    }

    /// With its legal text, which is longest in Czech.
    func applesMark(width: CGFloat, lead: CGFloat = 0, isRightToLeft: Bool) -> CGRect {
        CGRect(
            x: isRightToLeft ? width - lead - 118 : lead + 16, y: sheet - covered - rise - 34, width: 102,
            height: 20)
    }

    func roundButton(width: CGFloat, isRightToLeft: Bool) -> CGRect {
        CGRect(x: isRightToLeft ? 16 : width - 60, y: sheet - covered - 56, width: 44, height: 44)
    }
}
