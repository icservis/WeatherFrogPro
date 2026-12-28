import CoreGraphics

/// The sizes of what stands on the sky beside the number, as they were measured.
struct TodayWordSizes {
    var title: CGSize
    /// `nil` where nothing is said.
    var saying: CGSize?
    /// High and low.
    var reach: CGSize?
}

extension Motion {
    /// Where high and low stand, for the points scrolled. In a language that runs from the right the ring is on
    /// the other side, so they stand clear of the whole number.
    func reach(
        _ size: CGSize, beside figure: TemperatureFigure, isMirrored: Bool
    ) -> @Sendable (CGFloat) -> Pose {
        let edge = figure.edge(isMirrored: isMirrored)
        return { [height = figure.height, ring = isMirrored ? 0 : figure.degree.maxY] scrolled in
            range(
                beside: height, under: ring, x: min(edge, stage.line - size.width), size: size.height, scrolled)
        }
    }
}

extension TemperatureFigure {
    /// Where high and low begin beside it.
    fileprivate func edge(isMirrored: Bool) -> CGFloat { isMirrored ? width + 6 : degree.minX + 2 }
}

extension Stage {
    /// The rim hangs under the number, so a lower one brings it up. Pulled down it grows only as long as the line
    /// still holds it with high and low, `reach` large, beside it.
    func under(_ figure: TemperatureFigure, beside reach: CGSize?, isMirrored: Bool) -> Stage {
        var stage = self
        stage.figure = figure.height
        let room = reach.map { (line - $0.width) / figure.edge(isMirrored: isMirrored) } ?? .infinity
        stage.stretch = max(1, min(stretch, line / figure.width, room))
        return stage
    }

    /// Where words stand on the sky while the page is at rest. They are gone before they get far from there.
    func quiet(_ words: TodayWordSizes, beside figure: TemperatureFigure, isMirrored: Bool) -> [CGRect] {
        // As they lie on the screen.
        let sides = isMirrored ? sides.mirrored : sides
        func line(_ size: CGSize, endingAt foot: CGFloat) -> CGRect {
            let x = isMirrored ? self.size.width - Self.margin - size.width : Self.margin
            return CGRect(origin: CGPoint(x: x, y: foot - size.height), size: size)
        }
        var places = systemSigns(beside: sides)
        places.append(line(words.title, endingAt: headerTop + words.title.height))
        if let saying = words.saying { places.append(line(saying, endingAt: headerTop + header)) }
        if let reach = words.reach {
            let pose = Motion(stage: self).reach(reach, beside: figure, isMirrored: isMirrored)(0)
            // A pose counts from where the lines begin.
            let place = CGRect(origin: CGPoint(x: pose.x, y: pose.y), size: reach)
            places.append(isMirrored ? place.mirrored(in: size.width) : place)
        }
        return places.map { $0.offsetBy(dx: sides.leading, dy: 0) }
    }

    /// Where the system writes the time and its signs: beside the camera, or right across older screens. With room
    /// beside the page they stand there, under the camera.
    /// - Parameter sides: from left to right.
    func systemSigns(beside sides: PageSides) -> [CGRect] {
        guard sides.isEmpty else {
            return [(-sides.leading, sides.leading), (size.width, sides.trailing)].filter { $0.1 > 0 }.map { x, width in
                CGRect(x: x, y: 84, width: width, height: 70)
            }
        }
        guard safeTop > 40 else { return [CGRect(x: 0, y: 0, width: size.width, height: safeTop)] }
        return [(0.12, 0.15), (0.71, 0.23)].map { start, share in
            CGRect(x: start * size.width, y: safeTop / 2 - 11, width: share * size.width, height: 26)
        }
    }

    /// Down to here nothing covers the rows: below are the buttons, and in a sample build its sign over them.
    var freeFoot: CGFloat {
        #if SAMPLE_WEATHER
        size.height - 126
        #else
        size.height - 89
        #endif
    }

    /// How far the page is scrolled to show something on it whole, or from its beginning when it is too
    /// long for that. The rim is pinned then, where the page may rest.
    func offset(showing frame: CGRect) -> CGFloat {
        max(travel, min(frame.maxY - freeFoot, frame.minY - pin - 34))
    }

    /// The same for something that has just grown, or `nil` when it can be seen as the page stands.
    func offset(revealing frame: CGRect, scrolled: CGFloat) -> CGFloat? {
        guard frame.maxY - scrolled > freeFoot else { return nil }
        let offset = offset(showing: frame)
        return offset > scrolled ? offset : nil
    }
}
