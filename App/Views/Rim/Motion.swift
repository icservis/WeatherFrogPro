import CoreGraphics

/// Where a layer stands, scaled from its upper left corner.
struct Pose: Sendable, Hashable {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var opacity: Double = 1
}

/// Where everything stands after some points of scrolling. Pure functions, so that they can run off
/// the main actor.
struct Motion: Sendable, Hashable {
    var stage: Stage

    /// From 0 at rest to 1 once the rim is pinned.
    func progress(_ scrolled: CGFloat) -> CGFloat {
        stage.travel > 0 ? share(scrolled / stage.travel) : 1
    }

    func rim(_ scrolled: CGFloat) -> CGFloat {
        max(stage.pin, stage.rim - scrolled)
    }

    // MARK: Behind the sheet

    /// Pulled down the sky stretches, scrolled up it is pushed together. One that goes on beside the sheet stays.
    func sky(_ scrolled: CGFloat) -> Pose {
        guard stage.sides.isEmpty else { return Pose() }
        let pinned = (stage.pin + 24) / stage.rim
        return Pose(scaleY: scrolled < 0 ? 1 - scrolled / stage.rim : mix(1, pinned, progress(scrolled)))
    }

    func header(_ scrolled: CGFloat) -> Pose {
        Pose(x: Stage.margin, y: stage.headerTop)
    }

    /// The words under the name. They are gone before the number, on its way up, reaches them.
    func words(_ scrolled: CGFloat) -> Double {
        let way = stage.headerTop + stage.header + stage.figureGap - (stage.pin - stage.dockedTop)
        return 1 - share(progress(scrolled) * max(3, way / stage.figureGap))
    }

    /// The big number, laid out with its cap line at 0. Shrunk to a ninth it would get jagged, so near
    /// the end the small one takes over. It has the same shape in the same place, so it can change from
    /// one frame to the next. A cross-fade would add up both shadows.
    func figure(_ height: CGFloat, _ scrolled: CGFloat) -> Pose {
        let (foot, scale) = stand(height, scrolled)
        return Pose(
            x: Stage.margin, y: foot - height * scale, scaleX: scale, scaleY: scale,
            opacity: isDocked(scrolled) ? 0 : 1)
    }

    func docked(_ height: CGFloat, over big: CGFloat, _ scrolled: CGFloat) -> Pose {
        let (foot, bigScale) = stand(big, scrolled)
        let scale = bigScale * big / height
        return Pose(
            x: Stage.margin, y: foot - height * scale, scaleX: scale, scaleY: scale,
            opacity: isDocked(scrolled) ? 1 : 0)
    }

    /// Whether the big number is the one that is seen.
    func big(_ scrolled: CGFloat) -> Pose { Pose(opacity: isDocked(scrolled) ? 0 : 1) }

    private func isDocked(_ scrolled: CGFloat) -> Bool { progress(scrolled) >= 0.875 }

    /// The ring inside either number. At 30 pt it would be a dot, so it grows on the way, from its upper
    /// left corner at `left`, away from the digits.
    func ring(left: CGFloat, _ scrolled: CGFloat) -> Pose {
        let scale = mix(1, TemperatureFigure.dockedRing / TemperatureFigure.ringSize, progress(scrolled))
        return Pose(x: left * (1 - scale), scaleX: scale, scaleY: scale)
    }

    /// High and low, `size` high together, hang under the ring at the same share of the number's height,
    /// but clear of the frog's eyes. Beside a low number they would reach its ring then, which ends at `ring`
    /// at rest. They stay under it.
    func range(
        beside height: CGFloat, under ring: CGFloat, x: CGFloat, size: CGFloat, _ scrolled: CGFloat
    ) -> Pose {
        let (foot, scale) = stand(height, scrolled)
        let opacity = 1 - share(progress(scrolled) * 3)
        let hanging = foot - height * scale * 100 / Stage.figureHeight
        let frog = stage.frogSize.width * frog(scrolled).scaleX
        let overEyes = rim(scrolled) - frog * Stage.frogEyes - size - 10 * opacity
        let underRing = foot - (height - ring * self.ring(left: 0, scrolled).scaleY) * scale
        return Pose(x: Stage.margin + x * scale, y: max(underRing, min(hanging, overEyes)), opacity: opacity)
    }

    /// A name too long to stay beside the frog, and the cut one that takes over while he moves aside.
    func fullName(_ scrolled: CGFloat) -> Double { 1 - share((progress(scrolled) - 0.55) / 0.2) }
    func shortName(_ scrolled: CGFloat) -> Double { share((progress(scrolled) - 0.7) / 0.2) }

    /// Where the foot of a number of this height stands, and how much of its height is left.
    private func stand(_ height: CGFloat, _ scrolled: CGFloat) -> (foot: CGFloat, scale: CGFloat) {
        let progress = progress(scrolled)
        let foot = rim(scrolled) - mix(stage.foot, Stage.dockedFoot, progress)
        let top = mix(stage.rim - stage.foot - height, stage.pin - stage.dockedTop, progress)
        return (foot, min((foot - top) / height, stage.stretch))
    }

    // MARK: The sheet and the frog on it

    func sheet(_ scrolled: CGFloat) -> Pose {
        Pose(y: rim(scrolled))
    }

    func frog(_ scrolled: CGFloat) -> Pose {
        let progress = progress(scrolled)
        let pinned = stage.hasLargeText ? 1 : Stage.frogPinned
        let scale = mix(1, pinned, progress)
        let end = stage.size.width - stage.frogSize.width * pinned - 12
        let chin = Stage.frogChin * stage.frogSize.height / Stage.frogPicture.height
        return Pose(x: mix(stage.frogX, end, progress), y: rim(scrolled) - chin * scale, scaleX: scale, scaleY: scale)
    }

    /// His shadow, measured from the upper edge of the sheet it falls on.
    func frogShadow(_ scrolled: CGFloat) -> Pose {
        var pose = frog(scrolled)
        pose.x += 9 * pose.scaleX
        pose.y += 10 * pose.scaleY - rim(scrolled)
        return pose
    }
}

private func mix(_ from: CGFloat, _ to: CGFloat, _ share: CGFloat) -> CGFloat {
    from + (to - from) * share
}

private func share(_ value: CGFloat) -> CGFloat {
    min(1, max(0, value))
}
