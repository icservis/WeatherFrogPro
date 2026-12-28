import CoreGraphics

/// What a sky is composed for: how large it is, and what stands before it. In points, from its upper left corner, as
/// all of it lies on the screen.
struct SkyRoom: Sendable, Hashable {
    var size: CGSize
    /// Where the land begins: the upper edge of the sheet, or of whatever else ends the open sky.
    var rim: CGFloat
    /// The large number with its ring, at rest. Empty where there is none.
    var number = CGRect.zero
    /// Words, high and low, and the system's signs.
    var quiet: [CGRect] = []
    /// From where to where the clouds may stand that one looks at. Without it they stand after the number and the
    /// words, up to the edge of the sky, as on a phone.
    var free: ClosedRange<CGFloat>?
    /// The sky goes on beside the sheet, down to the foot of the window.
    var goesOnBelow = false
    /// Number and words begin at the right, as in a language that runs from there.
    var isMirrored = false

    /// Seen in a mirror.
    var mirrored: SkyRoom {
        var room = self
        room.number = number.isEmpty ? number : number.mirrored(in: size.width)
        room.quiet = quiet.map { $0.mirrored(in: size.width) }
        room.free = free.map { size.width - $0.upperBound...size.width - $0.lowerBound }
        room.isMirrored = !isMirrored
        return room
    }
}

extension SkyRoom {
    /// The sky of a phone's page.
    /// - Parameters:
    ///   - quiet: in the frame of the sky.
    ///   - isMirrored: the page runs from right to left.
    init(_ stage: Stage, number: TemperatureFigure, quiet: [CGRect] = [], isMirrored: Bool) {
        let sides = isMirrored ? stage.sides.mirrored : stage.sides
        let x = isMirrored ? stage.size.width - Stage.margin - number.width : Stage.margin
        self.init(
            size: stage.sky, rim: stage.rim,
            number: CGRect(
                x: sides.leading + x, y: stage.rim - stage.foot - number.height, width: number.width,
                height: number.height),
            quiet: quiet, goesOnBelow: !stage.sides.isEmpty, isMirrored: isMirrored)
    }
}

extension CGRect {
    func mirrored(in width: CGFloat) -> CGRect {
        CGRect(x: width - maxX, y: minY, width: self.width, height: height)
    }
}

extension SkyRoom {
    /// The same with so much more sky on both sides.
    func widened(by margin: CGFloat) -> SkyRoom {
        var room = self
        room.size.width += 2 * margin
        room.number = number.isEmpty ? number : number.offsetBy(dx: margin, dy: 0)
        room.quiet = quiet.map { $0.offsetBy(dx: margin, dy: 0) }
        room.free = free.map { $0.lowerBound + margin...$0.upperBound + margin }
        return room
    }
}

extension AirSky {
    /// The same clouds in the same places, for a room that is wider than its `width` by `margin` on both sides.
    func widened(by margin: CGFloat, in width: CGFloat) -> AirSky {
        var sky = self
        func move(_ drifts: [SkyDrift]) -> [SkyDrift] {
            drifts.map { drift in
                var drift = drift
                drift.frame.origin.x += margin
                // What lies from edge to edge does so here, too.
                if drift.repeats.isEmpty, drift.frame.width == width {
                    drift.frame = drift.frame.insetBy(dx: -margin, dy: 0)
                }
                return drift
            }
        }
        (sky.stars, sky.clouds, sky.silver) = (move(stars), move(clouds), move(silver))
        (sky.sparse, sky.bold, sky.before) = (move(sparse), move(bold), move(before))
        sky.thin = thin.map { $0.offsetBy(dx: margin, dy: 0) }
        sky.fields = fields.map { field in
            var field = field
            field.x = (field.x * width + margin) / (width + 2 * margin)
            field.width *= width / (width + 2 * margin)
            return field
        }
        return sky
    }
}

extension SkyDrift {
    /// Seen in a mirror as wide as the sky.
    func mirrored(in width: CGFloat) -> SkyDrift {
        var drift = self
        drift.frame = frame.mirrored(in: width)
        drift.speed.dx = -speed.dx
        drift.isMirrored.toggle()
        return drift
    }
}

extension SkyField {
    var mirrored: SkyField {
        var field = self
        field.x = 1 - x
        return field
    }
}
