import CoreGraphics

/// How the readout above the chart is arranged in the largest texts. It is worked out once for all hours, so
/// that nothing under it moves while the hours are read.
struct GraphHeadline: Sendable, Hashable {
    /// The weather stands beside the time, and the wind beside the rain.
    let isHourBeside, areRowsBeside: Bool
    /// What the longest hour leaves of the text's size.
    let titleScale, bodyScale: CGFloat
    /// The room of the rain, so that the wind stands still after it.
    let rainWidth: CGFloat
    /// How many lines the rain takes, which only a sentence needs more than one of.
    let rainLines: Int
    let hasWind: Bool
    let type: GraphType

    static let hourSpace: CGFloat = 18
    static let rowSpace: CGFloat = 28
    static let lineSpace: CGFloat = 2
    static let nameSpace: CGFloat = 6

    /// - Parameter isLow: a phone on its side. There the lines share their width even if they get smaller, or
    ///   the readout would leave the chart no height.
    init(_ readings: [GraphReading], width: CGFloat, isLow: Bool, type: GraphType) {
        let semibold = GraphFont(size: type.title, weight: .semibold, tracking: -0.02 * type.title)
        let regular = GraphFont(size: type.title, weight: .regular, tracking: -0.02 * type.title)
        let word = GraphFont(size: type.body, weight: .regular)
        let value = GraphFont(size: type.body, weight: .semibold)
        func widest(_ widths: [CGFloat]) -> CGFloat { widths.max() ?? 0 }
        // Without the space between the two, which does not shrink with the text.
        func row(_ row: GraphReading.Row) -> CGFloat {
            row.name.isEmpty ? word.width(row.value) : word.width(row.name) + value.width(row.value)
        }
        let hour = widest(readings.map { semibold.width($0.time) + regular.width(" " + $0.temperature) })
        let condition = widest(Set(readings.map(\.condition)).map(word.width))
        let rain = widest(Set(readings.map(\.rain)).map(row))
        let sentence = Set(readings.map(\.rain)).filter(\.name.isEmpty).map(\.value)
        let amount = widest(Set(readings.map(\.rain)).filter { !$0.name.isEmpty }.map(row))
        let wind = widest(Set(readings.compactMap(\.wind)).map(row))
        // Smaller than this, two lines are easier to read than one.
        let least: CGFloat = isLow ? 0.6 : 1
        let beside = (width - Self.hourSpace) / (hour + condition)
        let rows = (width - Self.rowSpace - 2 * Self.nameSpace) / max(rain + wind, 1)

        self.type = type
        hasWind = wind > 0
        isHourBeside = beside >= least
        areRowsBeside = hasWind && rows >= least
        titleScale = min(1, isHourBeside ? beside : width / hour)
        bodyScale = min(
            1, isHourBeside ? titleScale : width / max(condition, 1),
            areRowsBeside ? rows : (width - Self.nameSpace) / max(amount, wind, 1))
        rainWidth = areRowsBeside ? rain * bodyScale + Self.nameSpace : width
        let body = GraphFont(size: type.body * bodyScale, weight: .regular)
        rainLines = areRowsBeside ? 1 : sentence.map { body.lines($0, width: width) }.max() ?? 1
    }

    var titleSize: CGFloat { type.title * titleScale }
    var bodySize: CGFloat { type.body * bodyScale }
    var titleLine: CGFloat { (type.titleLine * titleScale).rounded(.up) }
    var bodyLine: CGFloat { (type.bodyLine * bodyScale).rounded(.up) }

    /// The same for every hour.
    var height: CGFloat {
        var height = titleLine + Self.lineSpace + CGFloat(rainLines) * bodyLine
        if !isHourBeside { height += Self.lineSpace + bodyLine }
        if hasWind, !areRowsBeside { height += Self.lineSpace + bodyLine }
        return height
    }
}
