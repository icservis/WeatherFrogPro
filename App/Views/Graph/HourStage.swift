import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// The distances of the chart whose hours are moved: `graph` and `road` in the content that moves, everything
/// else in the window. The rows are counted from its lower edge, and the line takes what they leave.
struct HourStage: Sendable, Hashable {
    /// What the system keeps for itself. At the sides that is the sensor housing of a phone on its side, or the camera
    /// and the clock of a closed iPhone Duo.
    struct Safe: Sendable, Hashable {
        var top: CGFloat = 0
        var bottom: CGFloat = 0
        var sides = PageSides()

        /// For a chart that is as far from one side as from the other.
        var side: CGFloat { max(sides.leading, sides.trailing) }
    }

    /// The hour that is read, under the hours or, on its side, at the left of them.
    struct Readout: Sendable, Hashable {
        var y: CGFloat = 0
        /// The large number: the height of its digits, the most it may be wide, and how far below `y` it begins.
        var number: CGFloat = 0
        var numberRoom: CGFloat = 0
        var numberTop: CGFloat = 0
        /// The left edge of the words, and their upper edges.
        var words: CGFloat = 0
        var condition: CGFloat = 0
        var rain: CGFloat = 0
        var wind: CGFloat = 0
        var hourSize: CGFloat = 22
        var conditionSize: CGFloat = 15
        /// The left edge of rain and wind: that of the words, or under the number where it is low.
        var rows: CGFloat = 0
        /// The right edge of the words, and that of the rain, which stands beside its own bars on its side.
        var end: CGFloat = 0
        var rainEnd: CGFloat = 0
        /// The wind stands at the right end of the rain's line.
        var isWindBeside = false
    }

    let graph: GraphStage
    let road: HourRoad
    let window: CGSize
    let readout: Readout
    /// Clear of both sides: the buttons, and the words under the hours.
    let margin, foot: PageSides
    /// The upper edge of the round buttons.
    let top: CGFloat
    /// The label of a sample build. The row with the mark begins at `graph.credit`.
    let label: CGFloat
    let creditHeight: CGFloat
    /// Rain begins here, and is full a little further down: nothing falls through words.
    let clear: CGFloat
    /// Keeps words out of the round corners and off the sensor housing.
    let glass: PageSides
    /// Held upright: the upper edge of the readout's own sheet, and the frog who holds it, in the window.
    let shelf: CGFloat?
    let frog: CGRect

    /// On its side: where night and rain come in at the right of the readout, from nothing to all of them.
    var rowsBegin: ClosedRange<CGFloat> { graph.first - 32...graph.first - 12 }

    var isUpright: Bool { graph.kind == .upright }
    var isStacked: Bool { graph.kind == .stacked }
    /// The hours go on under the camera and the clock of a closed iPhone Duo that is held upright. They are at one
    /// side; a phone on its side keeps the room of its housing free at both.
    var isBesideClock: Bool { graph.kind != .side && (glass.leading > 40) != (glass.trailing > 40) }

    static let clearing: CGFloat = 72
    static let button: CGFloat = 44
    /// The chart's height never gets less than this; the page scrolls instead.
    private static let leastLine: CGFloat = 40

    /// - Parameters:
    ///   - last: the last hour, counted from the first.
    ///   - hasNote: a line under the place's name.
    ///   - isDry: no hour has rain, so its row gives its room to the line.
    ///   - sight: where the page ends for the eye beside a list, 16 before the window or its camera.
    init(
        window: CGSize, safe: Safe, typeSize: DynamicTypeSize, last: Int, hasNote: Bool = false,
        isMirrored: Bool = false, hasLabel: Bool = Self.isSample, isDry: Bool = false, sight: CGFloat? = nil
    ) {
        let type = GraphType(typeSize)
        var plan = Plan(
            window: window, safe: safe, type: type, hasNote: hasNote, hasLabel: hasLabel, isDry: isDry)
        if typeSize.isAccessibilitySize || plan.low - plan.top < Self.leastLine {
            plan = Plan(stackedIn: window, safe: safe, typeSize: typeSize)
        }
        let road = HourRoad(
            first: plan.first, hourWidth: plan.hourWidth, after: plan.after, window: window.width, last: last,
            isMirrored: isMirrored)
        graph = GraphStage(plan, type: type, content: road.content, reach: window.width)
        self.road = road
        self.window = window
        readout = plan.readout
        margin = plan.margin
        foot = plan.foot
        top = plan.buttons
        label = plan.label
        creditHeight = plan.creditHeight
        clear = plan.names + type.nameLine + 2
        glass = PageSides(
            leading: plan.glass.leading,
            trailing: max(plan.glass.trailing, sight.map { window.width - $0 - 11 } ?? 0))
        shelf = plan.shelf
        frog = plan.frog
    }

    static var isSample: Bool {
        #if SAMPLE_WEATHER
        true
        #else
        false
        #endif
    }

    /// Where the line of the reading ends at a place in the window: behind the readout's sheet, but above the frog, or
    /// it would stand on his head.
    func readingEnd(at x: CGFloat) -> CGFloat {
        guard let shelf else { return isStacked ? graph.rain + graph.rainRoom : graph.wind + 18 }
        let beside = min(max((abs(x - frog.midX) - frog.width * 0.27) / 14, 0), 1)
        let (sheet, head) = (shelf + Stage.corner, frog.minY - 2)
        return head + (sheet - head) * beside
    }
}

/// The numbers on their way into a stage.
private struct Plan {
    var kind = GraphStage.Kind.upright
    var height: CGFloat
    var hourWidth: CGFloat
    var first: CGFloat = 0
    var after: CGFloat = 60
    var frogWidth: CGFloat = 0
    var margin = PageSides()
    var foot = PageSides()
    var glass: PageSides
    var buttons: CGFloat = 0
    var names: CGFloat = 0
    var top: CGFloat = 0
    var low: CGFloat = 0
    var hours: CGFloat = 0
    var rain: CGFloat = 0
    var rainRoom: CGFloat = 34
    var wind: CGFloat = 0
    var paper: CGFloat = 0
    var label: CGFloat = 0
    var credit: CGFloat = 0
    var creditHeight: CGFloat = 44
    var readout = HourStage.Readout()
    var shelf: CGFloat?
    var frog = CGRect.zero

    init(
        window: CGSize, safe: HourStage.Safe, type: GraphType, hasNote: Bool, hasLabel: Bool, isDry: Bool
    ) {
        height = window.height
        hourWidth = 0
        glass = Self.glass(safe)
        if window.height < 480, window.width > window.height {
            layOnItsSide(window, safe, type)
        } else {
            standUpright(window, safe, type, hasNote: hasNote, hasLabel: hasLabel)
            if isDry { giveUpRain(type) }
        }
    }

    /// A word may come as near as this to the edge of the window, and a little over that of a housing.
    private static func glass(_ safe: HourStage.Safe) -> PageSides {
        func side(_ housing: CGFloat) -> CGFloat { housing > 40 ? housing - 6 : 5 }
        return PageSides(leading: side(safe.sides.leading), trailing: side(safe.sides.trailing))
    }

    /// What larger text needs beyond the drawn sizes.
    private struct Growth {
        let small, body, figure, name, title: CGFloat

        init(_ type: GraphType) {
            small = type.smallLine - 16
            body = type.bodyLine - 20
            figure = type.figureLine - 20
            name = type.nameLine - 22
            title = type.titleLine - 28
        }
    }

    private mutating func standUpright(
        _ window: CGSize, _ safe: HourStage.Safe, _ type: GraphType, hasNote: Bool, hasLabel: Bool
    ) {
        let more = Growth(type)
        // As high as a phone without a home button, and the lowest of those with one.
        let isTall = max(window.width, window.height) >= 740
        let isLow = !isTall && window.height < 620
        func pick(_ tall: CGFloat, _ old: CGFloat, _ low: CGFloat) -> CGFloat { isTall ? tall : isLow ? low : old }

        margin = safe.sides + 16
        foot = safe.sides + 20
        hourWidth = min(max(window.width / 28.7, 12), 18)
        // The hours fill the window from its edge. The word under the first one begins where the number under it does.
        first = foot.leading + 12
        after = 60 + safe.sides.trailing

        buttons = max(safe.top, 24)
        // A note under the name can need more than the row of buttons and the air under it have.
        let note = hasNote ? max(0, 22 + type.titleLine / 2 + type.bodyLine + 3 - pick(66, 66, 58)) : 0
        names = buttons + pick(66, 66, 58) + note
        top = names + pick(122, 94, 78) + more.name

        // Mark and link under each other where one line cannot hold them.
        let link = GraphFont(size: type.small, weight: .regular).width(String(localized: "Other data sources"))
        creditHeight = type.small * 5.9 + 12 + link > window.width - foot.width ? 48 + type.smallLine : 44
        credit = window.height - (safe.bottom > 0 ? 28 : 0) - creditHeight
        label = hasLabel ? credit - 33 - more.small : credit

        readout.number = pick(74, 60, 44)
        readout.numberRoom = pick(138, 118, 92)
        readout.numberTop = pick(5, 5, 1)
        readout.words = foot.leading + readout.numberRoom + pick(18, 18, 14)
        readout.rows = isLow ? foot.leading : readout.words
        readout.hourSize = isLow ? type.title * 20 / 22 : type.title
        readout.condition = isLow ? (type.titleLine * 24 / 28).rounded() + 1 : type.titleLine
        readout.conditionSize = isTall ? type.name : type.body
        readout.rain = readout.condition + (isTall ? type.nameLine : type.bodyLine) + pick(8, 4, 11)
        // Larger than drawn the two do not fit beside each other.
        let isLarge = type.body > 15
        readout.wind = isLow && !isLarge ? readout.rain : readout.rain + type.bodyLine + pick(2, 1, 0)
        readout.isWindBeside = isLow && !isLarge
        (readout.end, readout.rainEnd) = (window.width - foot.trailing, window.width - foot.trailing)
        readout.y = label - readout.wind - type.bodyLine - pick(18, 13, 8)
        paper = readout.y

        let width = pick(176, 140, 112)
        let edge = readout.y - pick(20, 14, 10)
        shelf = edge
        // His hands lie before the edge.
        frog = CGRect(
            x: window.width - safe.sides.trailing - width - pick(18, 14, 8),
            y: edge - width * Stage.frogChin / Stage.frogPicture.width,
            width: width, height: width * Stage.frogPicture.height / Stage.frogPicture.width)
        rainRoom = pick(40, 30, 24)
        wind = frog.minY - pick(8, 6, 3) - type.smallLine
        rain = wind - rainRoom - pick(32, 32, 22) - more.small
        hours = rain - 22 - more.small
        low = hours - pick(52, 46, 40) - more.figure
    }

    /// The room of the rain goes to the line, but not all of it: it does not have to be a mountain.
    private mutating func giveUpRain(_ type: GraphType) {
        let hoursNow = wind - type.smallLine - (height >= 740 ? 22 : 14)
        low += hoursNow - hours
        (hours, rain, rainRoom) = (hoursNow, wind, 0)
    }

    private mutating func layOnItsSide(_ window: CGSize, _ safe: HourStage.Safe, _ type: GraphType) {
        kind = .side
        let more = Growth(type)
        let (width, height) = (window.width, window.height)
        margin = safe.sides.atLeast(20)
        foot = margin
        hourWidth = max(14, width / 48.5)
        frogWidth = 190
        first = margin.leading + frogWidth + 12
        after = margin.trailing + 13

        // Below a title bar.
        let down = max(0, safe.top - 8)
        // On the lowest phones everything moves together a little, or the line would have no height. From 0 to 1.
        let tight = min(max((69 - (height - 306 - down)) / 50, 0), 1)
        rainRoom = 34 - 14 * tight
        let up = down - 11 * tight
        buttons = 14 + up
        // On one line with the buttons, whatever the size of the text.
        names = 25 + up - more.name / 2
        top = 100 + up + more.name
        credit = height - 53 + 4 * tight
        label = credit + 8.5
        wind = height - 71 + 4 * tight - more.small
        rain = wind - 59 + 14 * tight - more.small
        hours = rain - 22 + 2 * tight - more.small
        low = hours - 54 + 8 * tight - more.figure
        paper = height - 72

        // Rain and wind on the lines of their rows, the rest above them.
        let rainLine = rain + 10
        let windLine = wind + 1 - (type.bodyLine - type.smallLine) / 2
        readout.y = rainLine - 54 - more.title - more.body
        readout.condition = type.titleLine - 1
        readout.rain = rainLine - readout.y
        readout.wind = windLine - readout.y + 1
        (readout.words, readout.rows) = (margin.leading, margin.leading)
        // The bars of the rain come in at the right of it, see `rowsBegin`.
        (readout.end, readout.rainEnd) = (first - 16, first - 34)
        readout.hourSize = type.title
        readout.conditionSize = type.body
    }

    /// The largest texts: the readout stands above the chart, and the page scrolls.
    init(stackedIn window: CGSize, safe: HourStage.Safe, typeSize: DynamicTypeSize) {
        kind = .stacked
        margin = safe.sides.atLeast(20)
        foot = margin
        glass = Self.glass(safe)
        height = max(GraphStage.stackedHeight(typeSize), min(window.height * 0.6, 420))
        hourWidth = min(max(window.width / 28.7, 12), 18)
        first = margin.leading + 14
        after = 60 + safe.sides.trailing
        let still = GraphStage(
            .stacked, size: CGSize(width: window.width, height: height), margin: safe.side, typeSize: typeSize)
        (names, top, low, hours) = (still.names, still.top, still.low, still.hours)
        (rain, rainRoom, wind, credit) = (still.rain, still.rainRoom, still.wind, still.credit)
        paper = still.paper
    }
}

extension GraphStage {
    fileprivate init(_ plan: Plan, type: GraphType, content: CGFloat, reach: CGFloat) {
        kind = plan.kind
        size = CGSize(width: content, height: plan.height)
        self.type = type
        margin = plan.margin.leading
        first = plan.first
        last = plan.first + CGFloat(Self.hourCount - 1) * plan.hourWidth
        (top, low) = (plan.top, plan.low)
        (names, hours, rain) = (plan.names, plan.hours, plan.rain)
        (wind, credit) = (plan.wind, plan.credit)
        rainRoom = plan.rainRoom
        title = .zero
        titleSize = type.title
        frogWidth = plan.frogWidth
        button = .zero
        // The zenith goes down to under the names of the days.
        skyTop = plan.names + type.nameLine
        paper = plan.paper
        isMoving = true
        bar = 0
        fade = 0
        self.reach = reach
    }
}
