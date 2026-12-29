import CoreGraphics

/// The distances of the page "Weather on the road" in whatever window it is shown, in points from the upper leading
/// corner of the window.
///
/// How large the text is does not come in here: what it takes is measured, and the measures below grow with it.
struct RoadStage: Sendable, Hashable {
    /// Where the sheet comes to rest.
    enum Rest: Sendable, Hashable, CaseIterable {
        /// Choosing both ends, and the same with a field that takes words.
        case start, typing
        /// The drive without its line, and with it.
        case low, up
    }

    /// What the window has room for.
    enum Arrangement: Sendable, Hashable {
        /// The sheet over the foot of the map, as on a phone upright.
        case phone
        /// The same over a wider map, where the line of the drive need not be put away.
        case across
        /// The sheet beside the road.
        case beside
    }

    let size: CGSize
    let safeTop: CGFloat
    let safeBottom: CGFloat
    /// What a phone on its side keeps for the camera and its round corners.
    let safeSides: PageSides
    /// The buttons stand in the title row of a Mac's window.
    let isMac: Bool
    let arrangement: Arrangement
    /// A drive lies on the sheet, whose line needs its room where it cannot be put away.
    var hasLine = true
    /// Known only once it is measured: from the edge of the sheet to the end of what lies on it, without the line of
    /// the drive and without the room of the home bar.
    var content: CGFloat = Self.usualContent
    /// The same for the two fields, with three places under them.
    var startContent: CGFloat = Self.usualStart

    /// The words of the capsule with the air around them.
    var capsuleWords: CGSize = .zero

    static let usualContent: CGFloat = 288
    static let usualStart: CGFloat = 370
    /// So much of the map stays over the sheet, or the road could not be seen beside its weather.
    static let leastMap: CGFloat = 270

    init(
        size: CGSize, safeTop: CGFloat, safeBottom: CGFloat, safeSides: PageSides = PageSides(), isMac: Bool = false
    ) {
        self.size = size
        self.safeTop = safeTop
        self.safeBottom = safeBottom
        self.safeSides = safeSides
        self.isMac = isMac
        // Lower than this nothing of the map would be left over a sheet. Narrower than 600 nothing would beside it.
        let isWide = size.width >= 700 && size.width > size.height
        arrangement = if isWide || size.height < Self.leastHeight && size.width >= 600 {
            .beside
        } else {
            size.width < 500 ? .phone : .across
        }
    }

    private static let leastHeight: CGFloat = 500
    /// As a phone on its side.
    var isLow: Bool { arrangement == .beside && size.height < Self.leastHeight }

    /// The line of the drive can be put away: where the map would be too low over it. Elsewhere it is always there.
    var folds: Bool {
        switch arrangement {
        case .phone: true
        case .across: size.height - safeBottom - max(content, Self.usualContent) - Self.lineRoom(Self.usualBand) < 420
        case .beside: false
        }
    }

    // MARK: The head

    static let button: CGFloat = 44
    private static let side: CGFloat = 16
    private static let usualCapsule: CGFloat = 226

    /// In a wide window where the other pages have their buttons, see `WideStage`.
    var headTop: CGFloat {
        if arrangement == .phone { return max(safeTop, Stage.leastTop) }
        return isMac ? 8 : max(isLow ? 20 : 36, safeTop + 4)
    }
    var headFoot: CGFloat { capsule.maxY }

    /// An iPad and a Mac have the window's own buttons at the leading side.
    var close: CGRect {
        let page = size.width - safeSides.trailing
        let x = arrangement == .phone ? Self.side : page - (page < 828 ? 22 : 28) - Self.button
        return CGRect(x: x, y: headTop, width: Self.button, height: Self.button)
    }

    /// With the destination, in the middle of the free map, or as near to it as the cross lets it.
    var capsule: CGRect {
        let air: CGFloat = 12, map = map(edge: 0)
        let end = arrangement == .phone ? size.width - close.maxX - air : close.minX - air
        let start = arrangement == .beside ? map.minX + air : size.width - end
        let width = min(end - start, max(Self.usualCapsule, capsuleWords.width))
        return CGRect(
            x: min(max(map.midX - width / 2, start), end - width), y: headTop, width: width,
            height: max(Self.button, capsuleWords.height))
    }

    // MARK: The sheet

    /// Where it begins at the side, and how wide it is.
    var sheet: (minX: CGFloat, width: CGFloat) {
        arrangement == .beside ? (safeSides.leading + 20, isLow ? 340 : 402) : (0, size.width)
    }
    /// What the window has beside it.
    var besideSheet: PageSides {
        PageSides(leading: sheet.minX, trailing: size.width - sheet.minX - sheet.width)
    }

    /// How many places are seen without scrolling, where there is so much room.
    var placesInSight: Int { arrangement == .beside ? 8 : 3 }

    /// Its upper edge. At rest over the foot of the window it is as high as what lies on it.
    func edge(_ rest: Rest) -> CGFloat {
        switch rest {
        case .start: edge(over: max(startContent, Self.usualStart))
        // Under the clock and the cross, with room for Apple's mark between them and the sheet.
        case .typing:
            switch arrangement {
            case .phone: max(headFoot + 4 + Self.markRise, Self.leastStrip)
            // The frog comes up under the cross.
            case .across: headFoot + 8 + Self.headRise
            case .beside: highest
            }
        case .low where folds: edge(over: max(content, Self.usualContent))
        case .low, .up:
            edge(over: max(content, Self.usualContent) + (folds || hasLine ? lineRoom : 0))
        }
    }

    private func edge(over content: CGFloat) -> CGFloat {
        max(highest, size.height - safeBottom - content)
    }

    /// Beside the road only the frog needs room over the sheet.
    private var highest: CGFloat { arrangement == .beside ? isLow ? 48 : 90 : Self.leastMap }

    /// How far the sheet goes from low to pulled up. Nothing where the map needs the room.
    var travel: CGFloat { edge(.low) - edge(.up) }

    /// The edge while a finger pulls, from low at 0 to up at 1.
    func edge(open: CGFloat) -> CGFloat { edge(.low) - travel * open }

    /// The room between the sentence and "Leave", for so much of the line of the drive, from 0 to 1. It is cut there,
    /// not squeezed.
    func room(open: CGFloat) -> CGFloat { Self.foldedRoom + lineRoom * open }

    static let foldedRoom: CGFloat = 18
    static let bandTop: CGFloat = 2
    /// How high the line of the drive is with its skies and times. Where the window is a little too low for all that
    /// lies on the sheet, it is lower before anything has to scroll.
    static let usualBand: CGFloat = 250
    static let leastBand: CGFloat = 214
    var band: CGFloat {
        let free = size.height - safeBottom - highest - max(content, Self.usualContent) - Self.lineRoom(0)
        return min(Self.usualBand, max(Self.leastBand, free))
    }

    /// What it takes more than the folded sheet has there, with 2 over it and 6 under it.
    var lineRoom: CGFloat { Self.lineRoom(band) }
    private static func lineRoom(_ band: CGFloat) -> CGFloat { bandTop + band + 6 - foldedRoom }

    static let grabber = CGRect(x: 24, y: 10, width: 36, height: 5)

    // MARK: Pulling

    /// - Parameters:
    ///   - start: how far it was open when the finger came down.
    ///   - points: how far the finger has gone since, downwards.
    func open(from start: CGFloat, moved points: CGFloat) -> CGFloat {
        guard travel > 0 else { return start }
        return min(1, max(0, start - points / travel))
    }

    /// Where a sheet goes that is let go at some points a second, downwards: to the end that it would have been nearer
    /// to a little later.
    func rest(open: CGFloat, speed: CGFloat) -> Rest {
        guard travel > 0 else { return open > 0.5 ? .up : .low }
        return open - speed * 0.2 / travel > 0.5 ? .up : .low
    }

    // MARK: On the edge

    private static let usualFrog: CGFloat = 236
    private static let frogAir: CGFloat = 18
    /// His head begins so far into his picture and is so wide, of its width. Beside it are only his hands.
    private static let head: (start: CGFloat, width: CGFloat) = (44 / 236, 160 / 236)

    /// Smaller only in the narrowest windows, where his head would lie on Apple's mark.
    private var frogWidth: CGFloat {
        if arrangement == .beside { return isLow ? 155 : Self.usualFrog }
        let room = size.width - Self.frogAir - mark(edge: 0).maxX - 8
        return min(Self.usualFrog, room / (1 - Self.head.start))
    }

    /// His whole picture, with the chin on the edge.
    func frog(edge: CGFloat) -> CGRect {
        let (width, picture) = (frogWidth, Stage.frogPicture)
        let height = width * picture.height / picture.width
        return CGRect(
            x: sheet.minX + sheet.width - Self.frogAir - width, y: edge - height * Stage.frogChin / picture.height,
            width: width, height: height)
    }

    /// His head, over the edge. Nothing on the map may lie under it.
    func frogHead(edge: CGFloat) -> CGRect {
        let frog = frog(edge: edge)
        let rise = isLow ? Self.headRise * frog.width / Self.usualFrog : Self.headRise
        return CGRect(
            x: frog.minX + frog.width * Self.head.start, y: edge - rise, width: frog.width * Self.head.width,
            height: rise + 4)
    }

    private static let headRise: CGFloat = 56
    private static let markRise: CGFloat = 24
    /// Over a sheet that leaves less, MapKit draws its mark no more: 106 still has it, 100 has not.
    private static let leastStrip: CGFloat = 112

    /// Apple's mark with its legal link. It is drawn by the map, which has to be told to put it here.
    /// Beside the sheet it stands at the foot of the window.
    func mark(edge: CGFloat) -> CGRect {
        let isBeside = arrangement == .beside, map = map(edge: edge)
        return CGRect(
            x: map.minX + 24, y: isBeside ? map.maxY - Self.markRise - 8 : edge - Self.markRise, width: 112, height: 18)
    }

    // MARK: The map

    /// What of it the sheet and the system leave free, over the sheet or beside it.
    func map(edge: CGFloat) -> CGRect {
        guard arrangement == .beside else { return CGRect(x: 0, y: 0, width: size.width, height: edge) }
        let start = sheet.minX + sheet.width
        return CGRect(x: start, y: 0, width: size.width - safeSides.trailing - start, height: size.height - safeBottom)
    }

    /// The middle of what is seen of the map, where one is before a road is chosen.
    func middle(_ rest: Rest) -> CGPoint {
        let map = map(edge: edge(rest))
        return CGPoint(x: map.midX, y: (headFoot + map.maxY - (arrangement == .beside ? 0 : Self.headRise)) / 2)
    }

    /// Where the road is fitted in, with room around it for the signs.
    func road(_ rest: Rest) -> CGRect {
        if arrangement != .phone, !hasSmallSigns(rest) {
            let map = map(edge: edge(rest)), side = min(140, max(70, map.width * 0.18)), top = headFoot + 34
            let foot = map.maxY - (arrangement == .beside ? 48 : 112)
            return CGRect(x: map.minX + side, y: top, width: map.width - 2 * side, height: max(40, foot - top))
        }
        let isSmall = hasSmallSigns(rest)
        let top = headFoot + (isSmall ? 22 : 34), foot = edge(rest) - (isSmall ? 58 : 112)
        return CGRect(x: 70, y: top, width: size.width - 140, height: max(40, foot - top))
    }

    /// The strip over a sheet with the line of the drive has no room for the large ones, also where a phone always has
    /// it.
    func hasSmallSigns(_ rest: Rest) -> Bool { folds && (rest == .up || rest == .low && travel == 0) }

    /// A map is not mirrored, what lies on it is.
    func onScreen(_ frame: CGRect, isMirrored: Bool) -> CGRect {
        isMirrored ? CGRect(x: size.width - frame.maxX, y: frame.minY, width: frame.width, height: frame.height) : frame
    }

    /// What the signs have to keep to, on the screen.
    func signRoom(_ rest: Rest, isMirrored: Bool) -> RoadSigns.Room {
        let edge = edge(rest), map = map(edge: edge)
        let head = headFoot + 6
        let foot = map.maxY - (arrangement == .beside ? 8 : hasSmallSigns(rest) ? 30 : 32)
        let frame = CGRect(x: map.minX + 8, y: head, width: map.width - 16, height: max(0, foot - head))
        return RoadSigns.Room(
            frame: onScreen(frame, isMirrored: isMirrored),
            taken: [close, capsule, frogHead(edge: edge), mark(edge: edge)].map {
                onScreen($0, isMirrored: isMirrored)
            },
            isMirrored: isMirrored)
    }
}
