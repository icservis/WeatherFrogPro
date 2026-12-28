import CoreGraphics
import Testing

struct MotionTests {
    /// Screens from the smallest to the largest phone, with one line of words, with many, and with
    /// the largest text.
    static let stages: [Stage] = [
        (320, 568, 20), (375, 667, 20), (375, 812, 50), (390, 844, 47), (402, 874, 62), (440, 956, 62),
    ].flatMap { width, height, safeTop in
        let size = CGSize(width: width, height: height)
        return [
            Stage(size: size, safeTop: safeTop),
            Stage(size: size, safeTop: safeTop, header: 104, title: 26),
            Stage(size: size, safeTop: safeTop, header: 150, title: 36),
            Stage(size: size, safeTop: safeTop, header: 190, title: 53, hasLargeText: true),
            Stage(size: size, safeTop: safeTop, header: 300, title: 53, hasLargeText: true),
            Stage(size: size, safeTop: safeTop, figure: 104),
        ]
    }
    private static let steps = 200

    private func offsets(_ stage: Stage) -> [CGFloat] {
        (0...Self.steps).map { stage.travel * CGFloat($0) / CGFloat(Self.steps) }
    }

    @Test(arguments: stages)
    func theFrogsChinStandsOnTheEdge(_ stage: Stage) {
        let motion = Motion(stage: stage)
        for scrolled in offsets(stage) + [-120, stage.travel + 500] {
            let frog = motion.frog(scrolled)
            let chin = frog.y + 93.5 / 128 * stage.frogSize.height * frog.scaleY
            #expect(abs(chin - motion.sheet(scrolled).y) < 0.001)
            // The shadow lies on the sheet and moves with it.
            let shadow = motion.frogShadow(scrolled)
            #expect(abs(shadow.y + motion.rim(scrolled) - frog.y - 10 * frog.scaleY) < 0.001)
        }
    }

    @Test(arguments: stages)
    func thePageStartsAndEndsWhereItShould(_ stage: Stage) {
        let motion = Motion(stage: stage)
        #expect(stage.travel > 0)
        #expect(motion.rim(0) == stage.rim)
        #expect(abs(motion.rim(stage.travel) - stage.pin) < 0.001)
        #expect(motion.rim(stage.travel + 500) == stage.pin)

        let height = min(stage.figure, stage.figureRoom)
        let rest = motion.figure(height, 0)
        #expect(rest.scaleY == 1)
        #expect(abs(rest.y + height + stage.foot - stage.rim) < 0.001)
        #expect(motion.docked(42, over: height, 0).opacity == 0)

        let pinned = motion.docked(42, over: height, stage.travel)
        #expect(pinned.opacity == 1)
        #expect(motion.figure(height, stage.travel).opacity == 0)
        // The drawing's number stands 12 to 33 pt over the rim, and grows with the name over it.
        #expect(abs(pinned.scaleY - 0.5 * stage.title / 26) < 0.001)
        #expect(abs(pinned.y + 12 + 21 * stage.title / 26 - stage.pin) < 0.001)
        #expect(pinned.y >= stage.headerTop + stage.title)
    }

    /// The number's height moves the rim, whatever it says, and only that does.
    @Test func theRimHangsUnderTheNumber() {
        let page = Stage(size: CGSize(width: 402, height: 874), safeTop: 62)
        func stage(_ text: String) -> (height: CGFloat, stage: Stage) {
            let figure = TemperatureFigure.fitting(text, height: page.figureRoom, line: page.line, beside: 68)
            return (figure.height, Stage(size: page.size, safeTop: page.safeTop, figure: figure.height))
        }
        let (usual, minus, hundred) = (stage("21°"), stage("−14°"), stage("104°"))
        #expect(usual.stage == page)
        #expect(stage("9°").stage == page)
        for long in [minus, hundred] {
            #expect(long.height < 170)
            #expect(abs(page.rim - long.stage.rim - (188 - long.height)) < 0.001)
            // The air over the number stays, and so does the header it is pinned under.
            let top = Motion(stage: long.stage).figure(long.height, 0).y
            #expect(abs(top - Motion(stage: page).figure(188, 0).y) < 0.001)
            #expect(long.stage.pin == page.pin)
        }
    }

    @Test(arguments: [320, 402, 440])
    func theEdgeGoesDownBesideItsCorners(_ width: CGFloat) {
        #expect(Stage.edge(at: 0, width: width) == 40)
        #expect(Stage.edge(at: width, width: width) == 40)
        #expect(Stage.edge(at: 40, width: width) == 0)
        #expect(Stage.edge(at: width / 2, width: width) == 0)
        #expect(abs(Stage.edge(at: 8, width: width) - 16) < 0.001)
    }

    /// Every step moves each layer by the same share of its whole way.
    @Test(arguments: stages)
    func nothingJumps(_ stage: Stage) {
        let motion = Motion(stage: stage)
        let height = stage.figureRoom
        let layers: [(CGFloat) -> Pose] = [
            motion.sky, motion.header, motion.sheet, motion.frog, motion.frogShadow,
            { motion.figure(height, $0) }, { motion.docked(42, over: height, $0) },
            { motion.ring(left: 250, $0) },
        ]
        let parts: [KeyPath<Pose, CGFloat>] = [\.x, \.y, \.scaleX, \.scaleY]
        for layer in layers {
            let poses = offsets(stage).map(layer)
            for part in parts {
                let values = poses.map { $0[keyPath: part] }
                let share = abs(values[Self.steps] - values[0]) / CGFloat(Self.steps)
                for (before, after) in zip(values, values.dropFirst()) {
                    #expect(abs(after - before) <= share * 1.01 + 0.0001)
                }
            }
        }
        for scrolled in offsets(stage) {
            let next = scrolled + stage.travel / CGFloat(Self.steps)
            let before = motion.range(beside: height, under: 38, x: 250, size: 56, scrolled)
            let after = motion.range(beside: height, under: 38, x: 250, size: 56, next)
            #expect(abs(after.opacity - before.opacity) <= 0.0151)
            // Held over his eyes they stand a few points higher at first, so not every step is alike.
            #expect(abs(after.y - before.y) <= stage.travel / CGFloat(Self.steps) * 1.5)
        }
    }

    /// Two at once would add up their shadows. Digits and ring stand where they stood before, so nothing
    /// is seen of the change.
    @Test(arguments: stages, ["21°", "8°", "−14°", "104°"])
    func oneNumberTakesOverFromTheOther(_ stage: Stage, text: String) {
        let motion = Motion(stage: stage)
        let figures = TemperatureFigures(text, height: stage.figureRoom, line: stage.line, beside: 68)
        func place(_ rect: CGRect, _ pose: Pose) -> CGRect {
            CGRect(
                x: pose.x + rect.minX * pose.scaleX, y: pose.y + rect.minY * pose.scaleY,
                width: rect.width * pose.scaleX, height: rect.height * pose.scaleY)
        }
        for scrolled in offsets(stage) {
            let big = motion.figure(figures.big.height, scrolled)
            let small = motion.docked(figures.docked.height, over: figures.big.height, scrolled)
            #expect([big.opacity, small.opacity].sorted() == [0, 1])
            let parts: [(TemperatureFigure) -> CGRect] = [
                \.outline.boundingRect,
                { place($0.ring.boundingRect, motion.ring(left: $0.degree.minX, scrolled)) },
            ]
            for part in parts {
                let (one, other) = (place(part(figures.big), big), place(part(figures.docked), small))
                #expect(abs(one.minX - other.minX) < 0.01 && abs(one.maxX - other.maxX) < 0.01)
                #expect(abs(one.minY - other.minY) < 0.01 && abs(one.maxY - other.maxY) < 0.01)
            }
        }
        // It grows away from the digits, up to the size that is still a ring in the header.
        let ring = place(figures.docked.degree, motion.ring(left: figures.docked.degree.minX, stage.travel))
        #expect(abs(ring.minX - figures.docked.degree.minX) < 0.01)
        #expect(abs(ring.width / figures.docked.degree.width - 0.7 / 0.42) < 0.01)
    }

    /// His hands take up 17 to 822 of the 848 pixels of his picture.
    @Test(arguments: stages)
    func theFrogStaysOnTheScreen(_ stage: Stage) {
        let motion = Motion(stage: stage)
        for scrolled in offsets(stage) {
            let frog = motion.frog(scrolled)
            let width = stage.frogSize.width * frog.scaleX
            #expect(frog.x + width * 17 / 848 >= 0)
            #expect(frog.x + width * 822 / 848 <= stage.size.width)
        }
    }

    /// It grows a little while the page is pulled down, and still nothing beside it goes over the edge.
    @Test(arguments: stages.filter { !$0.hasLargeText }, ["9°", "21°", "−14°", "104°"])
    func pulledDownTheNumberStaysOnThePage(_ stage: Stage, text: String) {
        let reach = CGSize(width: 62, height: 56)
        let edge = stage.size.width - 12 + 0.001
        for isMirrored in [false, true] {
            let figure = TemperatureFigure.fitting(
                text, height: stage.figureRoom, line: isMirrored ? stage.line - 68 : stage.line,
                beside: isMirrored ? 0 : 68)
            let motion = Motion(stage: stage.under(figure, beside: reach, isMirrored: isMirrored))
            for scrolled: CGFloat in [0, -10, -60, -250] {
                let number = motion.figure(figure.height, scrolled)
                #expect(number.scaleX > 0.999 && number.scaleX <= 1.06)
                #expect(number.x + figure.width * number.scaleX <= edge)
                #expect(motion.reach(reach, beside: figure, isMirrored: isMirrored)(scrolled).x + reach.width <= edge)
            }
            if text == "9°" { #expect(motion.figure(figure.height, -250).scaleX == 1.06) }
        }
    }

    /// Beside its round corners the sheet begins lower.
    @Test(arguments: stages)
    func theSkyReachesUnderTheSheet(_ stage: Stage) {
        let motion = Motion(stage: stage)
        for scrolled in offsets(stage) + [-120, stage.travel + 500] {
            #expect(stage.skyHeight * motion.sky(scrolled).scaleY >= motion.rim(scrolled) + Stage.corner)
        }
    }

    /// Two rows of 28 pt, clear of the frog's eyes. The largest texts have them on the sheet.
    @Test(arguments: stages.filter { !$0.hasLargeText }, ["21°", "8°", "104°", "−23°", "−40°"])
    func highAndLowStandBetweenTheRingAndTheFoot(_ stage: Stage, text: String) {
        let figure = TemperatureFigure.fitting(text, height: stage.figureRoom, line: stage.line, beside: 68)
        var stage = stage
        stage.figure = figure.height
        let motion = Motion(stage: stage)
        for scrolled in offsets(stage) {
            let range = motion.range(
                beside: figure.height, under: figure.degree.maxY, x: 0, size: 56, scrolled)
            guard range.opacity > 0 else { continue }
            let number = motion.figure(figure.height, scrolled)
            let ring = figure.degree.height * motion.ring(left: figure.degree.minX, scrolled).scaleY
            #expect(range.y >= number.y + ring * number.scaleY - 0.001)
        }
        let rest = motion.range(beside: figure.height, under: figure.degree.maxY, x: 0, size: 56, 0)
        #expect(rest.y + 56 <= stage.rim - 0.21 * stage.frogSize.width)
    }

    @Test(arguments: stages)
    func theSmallNumberTakesOverExactlyOnTopOfTheBigOne(_ stage: Stage) {
        let motion = Motion(stage: stage)
        let height = stage.figureRoom
        for scrolled in offsets(stage) {
            let big = motion.figure(height, scrolled)
            let small = motion.docked(42, over: height, scrolled)
            #expect(abs(big.y - small.y) < 0.001)
            #expect(abs(big.scaleY * height - small.scaleY * 42) < 0.001)
        }
    }

    @Test(arguments: stages, [1, 0.8, 0.5])
    func theNumberNeverCoversTheWords(_ stage: Stage, share: CGFloat) {
        let motion = Motion(stage: stage)
        let height = min(stage.figure, stage.figureRoom) * share
        for scrolled in offsets(stage) + [-120, -40] {
            let top = motion.figure(height, scrolled).y
            #expect(top >= stage.headerTop + stage.title)
            if motion.words(scrolled) > 0 {
                #expect(top >= stage.headerTop + stage.header)
            }
        }
    }

    @Test(arguments: stages)
    func theHeaderStaysBelowTheSafeArea(_ stage: Stage) {
        let motion = Motion(stage: stage)
        for scrolled in offsets(stage) + [-120, stage.travel + 500] {
            #expect(motion.header(scrolled).y >= stage.safeTop)
            #expect(motion.header(scrolled).y + stage.title < motion.rim(scrolled))
        }
    }

    /// At rest, at the pin and wherever a finger left it: only the two ends and what lies beyond.
    @Test(arguments: stages, [-3, -0.1, 0, 0.1, 3])
    func thePageNeverRestsBetweenTheRimAndThePin(_ stage: Stage, velocity: CGFloat) {
        let stop = RimStop(travel: stage.travel)
        for y in offsets(stage) + [-50, stage.travel + 1, 2000] {
            let rest = stop.rest(at: y, velocity: velocity)
            #expect(rest <= 0 || rest >= stage.travel)
            if y <= 0 || y >= stage.travel { #expect(rest == y) }
        }
        #expect(stage.pageHeight - stage.size.height >= stage.travel - 0.001)
    }

    @Test func aFlickGoesOnAndASlowReleaseGoesToTheNearerEnd() {
        let stop = RimStop(travel: 200)
        #expect(stop.rest(at: 20, velocity: 1) == 200)
        #expect(stop.rest(at: 180, velocity: -1) == 0)
        #expect(stop.rest(at: 99, velocity: 0) == 0)
        #expect(stop.rest(at: 101, velocity: 0) == 200)
    }
}
