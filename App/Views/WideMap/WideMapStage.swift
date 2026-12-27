import CoreGraphics

/// The measures of choosing on a map in a wide window, where it stands in the place of the page.
///
/// `x` counts from the sheet's own edge, `y` from the top of the window. In a language that runs from the right all
/// of it is mirrored, but not what a map is told: that is counted from the left and from the rim.
struct WideMapStage: Hashable, Sendable {
    /// Of longitude: an iPad shows the middle of Europe.
    static let pointsPerDegree = 16.2
    static let frogWidth: CGFloat = 230

    /// The page's.
    let stage: WideStage
    /// Of the title, measured.
    var titleHeight: CGFloat = 34

    // MARK: The sky

    /// The title stands where the page names its place.
    var titleWidth: CGFloat {
        let free = stage.page - stage.start - stage.capsuleMargin - stage.capsuleWidth(1) - 16
        return stage.hasLargeText ? free : min(460, stage.page - 330)
    }
    /// The upper edge of the sheet that the map lies on.
    var rim: CGFloat { stage.wordsTop + max(isBeside ? 62 : 92, titleHeight + (stage.hasSnow ? 22 : 14)) }
    var sheet: CGFloat { stage.height - rim }

    /// His picture, with the chin on the rim. The largest text needs his room.
    var frog: CGRect? {
        guard !stage.hasLargeText else { return nil }
        let width = isBeside ? 155 : Self.frogWidth
        let scale = width / Stage.frogPicture.width
        return CGRect(
            x: stage.page - width - (stage.isNarrow ? 84 : 92), y: rim - Stage.frogChin * scale,
            width: width, height: Stage.frogPicture.height * scale)
    }

    // MARK: The form beside the map

    /// On a phone on its side the panel would leave nothing of the map. There the form of an upright phone stands at
    /// the map's end, as high as the sheet.
    var isBeside: Bool { stage.isLow }
    /// Between the map and the system's bar.
    var formWidth: CGFloat { isBeside ? min(320, stage.page * 0.45).rounded() : 0 }
    /// What nothing lies on.
    var mapWidth: CGFloat { stage.page - stage.lead - formWidth }
    /// Apple's mark is clear of the system's bar at the foot.
    static let foot: CGFloat = 12

    // MARK: The panel over the map's foot

    /// Its rows lie beside each other. With the largest text they stand in one column, as on a phone.
    var hasRows: Bool { !stage.hasLargeText && !isBeside }
    /// The same with and without a pin. On an iPad the row with the mark is clear of the system's bar.
    var panelHeight: CGFloat { stage.isMac ? 178 : 192 }
    /// Between the margins.
    var inner: CGFloat { stage.page - 2 * stage.margin }
    /// What stands at its start ends before a fold.
    private var half: CGFloat { (stage.foldBand?.lowerBound ?? .infinity) - stage.margin }
    /// The town the pin is near.
    var wordsWidth: CGFloat { min(inner, half) }
    var fieldWidth: CGFloat { min(320, stage.page * 0.4, half) }
    /// "Pin" and "Show weather", at the end of the field's row.
    var buttonsWidth: CGFloat { inner - fieldWidth - 16 }

    // MARK: On the map

    /// Where no label may stand, beside Apple's mark: over the rim, which would cut it, under the panel, the frog's
    /// hands and an iPhone Duo's bar, and on a Mac's compass.
    func taken(covered: CGFloat, isRightToLeft: Bool) -> [CGRect] {
        var rects = [
            CGRect(x: 0, y: -100, width: stage.sheetWidth, height: 100),
            CGRect(x: 0, y: sheet - covered, width: stage.sheetWidth, height: covered),
        ]
        if let frog { rects.append(CGRect(x: frog.minX, y: 0, width: frog.width, height: frog.maxY - rim + 4)) }
        if stage.isMac {
            // It is always there. In a language from the right the legal text stands under it.
            rects.append(CGRect(x: stage.page - 59, y: sheet - covered - 59, width: 44, height: 44))
        }
        let end = formWidth + stage.bar
        if end > 0 { rects.append(CGRect(x: stage.sheetWidth - end, y: 0, width: end, height: sheet)) }
        if stage.lead > 0 { rects.append(CGRect(x: 0, y: 0, width: stage.lead, height: sheet)) }
        guard isRightToLeft else { return rects }
        return rects.map { CGRect(x: stage.sheetWidth - $0.maxX, y: $0.minY, width: $0.width, height: $0.height) }
    }
}

/// Moving a map with the keys, which MapKit does not do by itself.
enum MapStep {
    /// In seconds.
    static let duration = 0.2

    /// Whether the map is not where the last key brings it yet.
    static func isOnItsWay(after time: Duration) -> Bool { time < .seconds(duration + 0.1) }

    /// The map ends at 85 degrees. A camera nearer to a pole would have to stand on the ground to keep the scale.
    static func latitude(_ latitude: Double) -> Double { min(84, max(-84, latitude)) }

    /// - Parameter isLong: with the Shift key.
    static func way(x: Int, y: Int, isLong: Bool) -> CGSize {
        let length = isLong ? 240 : 80
        return CGSize(width: x * length, height: y * length)
    }

    /// A camera's distance is in metres, and nearer to a pole there are fewer of them to a degree of longitude.
    /// With this one the map keeps its scale.
    static func distance(_ distance: Double, from old: Double, to new: Double) -> Double {
        distance * cos(new * .pi / 180) / cos(old * .pi / 180)
    }
}
