import CoreGraphics
import SwiftUI

/// The distances of the chart, in points from its upper left corner.
struct GraphStage: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        /// Low and wide, as a phone on its side. The frog holds a shelf before the first hour, with the
        /// readout under him.
        case side
        /// The same with the room of a large window.
        case wide
        /// For the largest texts and for narrow windows: the readout stands above the chart.
        case stacked
        /// A phone held upright: the hours fill the window, and under them the frog holds the readout's own sheet.
        case upright
    }

    let kind: Kind
    let size: CGSize
    let type: GraphType
    /// Clear of the sensor housing, at both ends.
    let margin: CGFloat
    /// The running hour and the last of the 72.
    let first, last: CGFloat
    /// Where the warmest and the coldest hour stand when they are nine degrees or more apart.
    let top, low: CGFloat
    /// The upper edges of the rows.
    let names, hours, rain, wind, credit: CGFloat
    /// The longest column of rain.
    let rainRoom: CGFloat
    /// The upper left corner of the place's name.
    let title: CGPoint
    let titleSize: CGFloat
    let frogWidth: CGFloat
    /// The close button, a circle of 44.
    let button: CGPoint
    /// Where the sky begins to change towards its lower colours, and where the sheet has become plain paper.
    let skyTop, paper: CGFloat
    /// Wider than the window and moved with a finger, see `HourStage`. The name of the place, the days and the
    /// buttons are the page's then.
    let isMoving: Bool
    /// What the system's bar takes at the end of an iPhone Duo. The sky and the sheet go on under it.
    let bar: CGFloat
    /// Beside open places the sky comes out of the window's own over this width.
    let fade: CGFloat
    /// How far the sky and the sheet of moving hours are drawn beyond both ends. A finger that pulls them further
    /// than they go never comes to an edge.
    let reach: CGFloat

    /// How many hours the chart is wide.
    static let hourCount = 72
    var hourWidth: CGFloat { (last - first) / CGFloat(Self.hourCount - 1) }

    /// - Parameters:
    ///   - margin: what a sensor housing takes at one end.
    ///   - bar: what a title bar takes at the top. None on a phone on its side.
    init(size: CGSize, margin: CGFloat, typeSize: DynamicTypeSize, bar: CGFloat = 0) {
        func stage(_ kind: Kind) -> GraphStage {
            GraphStage(kind, size: size, margin: margin, typeSize: typeSize, bar: bar)
        }
        #if os(macOS)
        let isMac = true
        #else
        let isMac = false
        #endif
        let kind = Self.kind(size, typeSize: typeSize)
        var best = kind == .wide
            ? GraphStage(filling: WideStage(size: size, hasPlacesOpen: false, isMac: isMac, safeTop: bar), typeSize)
            : stage(kind)
        // Large text in a low window. The lower arrangement has more room for the line, and a page that
        // scrolls has enough.
        if best.kind == .wide, best.lineHeight < 64 { best = stage(.side) }
        if best.kind == .side, best.lineHeight < 40 { best = stage(.stacked) }
        self = best
    }

    /// In the place of a wide window's page. The window has chosen its arrangement already, and the chart keeps to
    /// it: beside open places it may be as narrow as a phone's page.
    init(_ window: WideStage, typeSize: DynamicTypeSize) {
        let whole = GraphStage(filling: window, typeSize)
        guard typeSize.isAccessibilitySize || whole.lineHeight < Self.leastLine - 1 else {
            self = whole
            return
        }
        // As high as it needs to be. The page scrolls.
        let height = max(Self.stackedHeight(typeSize), min(window.height * 0.6, 420))
        self.init(
            .stacked, size: CGSize(width: window.page, height: height), margin: window.margin, typeSize: typeSize)
    }

    /// The rows are counted from the foot of the window. A high one gives them more air and has a steeper line.
    private init(filling window: WideStage, _ typeSize: DynamicTypeSize) {
        let type = GraphType(typeSize)
        // What the rows need beyond their drawn size.
        let small = max(0, type.smallLine - 16)
        let figure = max(0, type.figureLine - 20)
        let name = max(0, type.nameLine - 22)

        kind = .wide
        size = CGSize(width: window.sheetWidth, height: window.height)
        self.type = type
        margin = window.margin
        bar = window.bar
        fade = window.hasPlacesOpen || window.isPushed ? 90 : 0
        frogWidth = min(max(window.page * 0.25, 190), 260).rounded()
        first = margin + frogWidth + 14
        last = window.page - 48
        title = CGPoint(x: margin, y: window.wordsTop)
        titleSize = (type.title * 28 / 22).rounded()
        names = window.wordsTop + 7
        button = CGPoint(x: window.page - window.capsuleMargin - 44, y: window.capsuleTop)
        credit = window.height - (window.isMac ? 56 : 66)
        rainRoom = min(max(window.height * 0.085, 34), 116).rounded()

        let (room, width, foot) = (rainRoom, last - first, credit)
        let air = min(max((window.height - 700) / 30, 0), 22)
        let steepness = min(max(0.46 + (size.height / max(size.width, 1) - 0.8) * 0.52, 0.46), 1)
        let highest = window.wordsTop + 118 + name
        /// - Parameter tight: from 0 as drawn to 1, where everything has moved together by 60 points.
        func rows(_ tight: CGFloat) -> (wind: CGFloat, rain: CGFloat, hours: CGFloat, low: CGFloat, top: CGFloat) {
            let wind = foot - 60 - air - 2 * small + 10 * tight
            let rain = wind - 46 - air - room - small + 16 * tight
            let hours = rain - 24 - air / 2 - small + 4 * tight
            let low = hours - 48 - air - figure + 8 * tight
            return (wind, rain, hours, low, max(highest - 22 * tight, low - width * steepness).rounded())
        }
        let drawn = rows(0)
        // In the lowest windows and with large text the line would have no height.
        let short = min(max((Self.leastLine - drawn.low + drawn.top) / 60, 0), 1)
        (wind, rain, hours, low, top) = short > 0 ? rows(short) : drawn
        skyTop = 0
        paper = max(size.height - 72, hours)
        isMoving = false
        reach = 0
    }

    /// The line is never flatter.
    private static let leastLine: CGFloat = 40

    /// As the public one, in an arrangement that is chosen already. A large window's comes from its `WideStage`.
    init(
        _ kind: Kind, size: CGSize, margin inset: CGFloat, typeSize: DynamicTypeSize, bar: CGFloat = 0
    ) {
        let type = GraphType(typeSize)
        let (width, height) = (size.width, size.height)
        // What the rows need beyond their drawn size.
        let small = max(0, type.smallLine - 16)
        let figure = max(0, type.figureLine - 20)
        let name = max(0, type.nameLine - 22)

        self.kind = kind
        self.size = size
        self.type = type
        skyTop = 0
        isMoving = false
        self.bar = 0
        fade = 0
        reach = 0
        switch kind {
        case .side, .upright, .wide:
            // On the lowest phones and with large text everything moves together a little, or the line would
            // have no height. From 0 to 1.
            let down = max(0, bar - 8)
            let room = height - 290 - 3 * small - figure - name - down
            let tight = min(max((72 - room) / 38, 0), 1)
            margin = max(28, inset)
            frogWidth = width < 700 ? 160 : 190
            first = margin + frogWidth + 12
            last = width - margin - 13
            rainRoom = 34 - 14 * tight
            credit = height - 46
            wind = height - 70 + 4 * tight - small
            rain = wind - 60 + 14 * tight - small
            hours = rain - 22 + 2 * tight - small
            low = hours - 40 + 7 * tight - figure
            let up = down - 11 * tight
            top = 98 + name + up - 5 * tight
            names = 25 + up
            button = CGPoint(x: margin, y: 14 + up)
            title = CGPoint(x: margin + 56, y: 22 + up - max(0, type.titleLine - 28) / 2)
            titleSize = type.title
        case .stacked:
            margin = max(20, inset)
            frogWidth = 0
            first = margin + 14
            last = width - margin - 13
            rainRoom = 34
            names = 10
            top = names + type.nameLine + 51
            // From below: the sum of a spell, the columns, the hours, the figures.
            rain = height - 10 - type.smallLine - 3 - rainRoom
            hours = rain - 6 - type.smallLine
            low = hours - 20 - type.figureLine
            wind = height
            credit = height
            button = .zero
            title = .zero
            titleSize = type.title
        }
        paper = kind == .side ? height - 72 : max(height - 72, hours)
    }

    /// Between the warmest and the coldest hour.
    var lineHeight: CGFloat { low - top }

    /// While a page comes up the system may first lay it out in no size at all, where there is nothing to draw.
    var hasRoom: Bool { hourWidth > 0 && top > 0 && lineHeight > 0 }

    /// By the size alone. Large text may still ask for another arrangement.
    private static func kind(_ size: CGSize, typeSize: DynamicTypeSize) -> Kind {
        if typeSize.isAccessibilitySize || size.width < 560 { return .stacked }
        // As high as a phone is wide, and lower than half of its width.
        return size.height < 480 || size.height < 680 && size.width > size.height * 1.5 ? .side : .wide
    }

    /// The height a stacked chart asks for.
    static func stackedHeight(_ typeSize: DynamicTypeSize) -> CGFloat {
        let type = GraphType(typeSize)
        return 10 + type.nameLine + 51 + 120 + 20 + type.figureLine + 2 * type.smallLine + 53
    }

    /// All that is drawn, from the upper edge to the lower one.
    var whole: CGRect { CGRect(x: -reach, y: 0, width: size.width + 2 * reach, height: size.height) }

    func x(_ slot: Double) -> CGFloat { first + CGFloat(slot) * hourWidth }
    func slot(_ x: CGFloat) -> Double { Double((x - first) / hourWidth) }

    /// The frog's chin rests on the line's own height.
    var frogSize: CGSize {
        CGSize(width: frogWidth, height: frogWidth * Stage.frogPicture.height / Stage.frogPicture.width)
    }
    var frogChin: CGFloat { frogWidth * Stage.frogChin / Stage.frogPicture.width }

    /// Nothing of the chart comes before this, and nothing passes the safe edge.
    var start: CGFloat { kind == .stacked ? margin : first - 4 }
    var end: CGFloat { isMoving ? size.width : size.width - bar - margin }
    /// In a large window the close button stands after the names.
    var namesEnd: CGFloat { kind == .wide ? button.x - 14 : end }

    /// Where the sky's colours have reached the horizon, and where its picture ends behind the sheet.
    var horizon: CGFloat { low + 5 }
    var skyHeight: CGFloat { hours + 12 }
    /// How much of the chart's own sky there is, from 0 at its very beginning beside open places.
    func skyThickness(_ x: CGFloat) -> Double { fade > 0 ? Double(min(max(x / fade, 0), 1)) : 1 }
    /// How far down the way from the top of the sky to the horizon.
    func skyShare(_ y: CGFloat) -> Double { Double((y - skyTop) / (horizon - skyTop)) }

    /// The line of the place's name, and in a large window the note that stands under it.
    var titleLine: CGFloat { (titleSize * (kind == .wide ? 34.0 / 28 : 28.0 / 22)).rounded() }
    var note: CGPoint { CGPoint(x: title.x, y: title.y + titleLine + 2) }

    /// Upper edge of the running hour's words: under the frog's hands, over the caption of the rain.
    func reading(below edge: CGFloat) -> CGFloat {
        let highest = kind == .side ? CGFloat(204) : 0
        return min(max(highest, edge + frogWidth * 0.14), rain - 1 - type.titleLine - type.bodyLine)
    }
}
