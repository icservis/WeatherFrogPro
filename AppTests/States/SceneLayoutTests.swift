import CoreGraphics
import Testing

struct SceneLayoutTests {
    private static let phones = [
        (CGSize(width: 402, height: 874), 62.0), (CGSize(width: 440, height: 956), 62),
        (CGSize(width: 375, height: 667), 20), (CGSize(width: 320, height: 693), 47),
        (CGSize(width: 420, height: 700), 32),
    ] as [(CGSize, CGFloat)]

    private static let kinds: [(SceneLayout.Kind, SceneSign, CGFloat)] = [
        (.waiting, .dots, 223), (.waiting, .asleep, 223), (.start(hasFoot: false), .question, 246),
        (.start(hasFoot: true), .question, 299),
    ]

    /// The numbers of the drawings.
    @Test func thePagesStandAsDrawn() throws {
        let size = CGSize(width: 402, height: 874)
        let waiting = SceneLayout(.waiting, sign: .asleep, size: size, safeTop: 62, header: 134)
        #expect(waiting.stage.rim == 568)
        #expect(waiting.stage.frogX == 31 && waiting.stage.frogSize.width == 340)
        #expect(waiting.sign?.foot == 54)
        let start = SceneLayout(.start(hasFoot: false), sign: .question, size: size, safeTop: 62, header: 70)
        #expect(start.stage.rim == 552)
        #expect(start.stage.frogX == 11 && start.stage.frogSize.width == 380)
        // From 162 down to 474.
        #expect(start.sign == SignStand(sign: .question, room: 312, foot: 78))
        #expect(SignFigure.line(.question, width: 402).x == 108)
    }

    @Test(arguments: phones, kinds)
    func signFrogAndSheetHaveTheirRoom(
        phone: (size: CGSize, safeTop: CGFloat), page: (kind: SceneLayout.Kind, sign: SceneSign, least: CGFloat)
    ) {
        for header in stride(from: CGFloat(28), through: 420, by: 14) {
            for hasLargeText in [false, true] {
                let layout = SceneLayout(
                    page.kind, sign: page.sign, size: phone.size, safeTop: phone.safeTop, header: header,
                    hasLargeText: hasLargeText)
                let stage = layout.stage, words = stage.headerTop + header
                let eyes = stage.rim - Stage.frogEyes * stage.frogSize.width
                #expect(eyes >= words + 25, "\(header)")
                #expect(stage.frogX >= 0 && stage.frogX + stage.frogSize.width <= phone.size.width)
                if let sign = layout.sign {
                    #expect(stage.rim <= phone.size.height - page.least)
                    let top = stage.rim - sign.foot - (sign.sign == .dots ? SignFigure.dots.height : sign.room)
                    #expect(top >= words + 25.9)
                    if sign.sign != .dots { #expect(sign.room >= SceneLayout.leastSign) }
                }
            }
        }
    }

    @Test(arguments: [320, 375, 402, 440] as [CGFloat])
    func noSignReachesTheEdge(width: CGFloat) {
        for sign in [SceneSign.dots, .asleep, .question] {
            let line = SignFigure.line(sign, width: width)
            #expect(line.x >= Stage.margin && line.x + line.width <= width - 18)
        }
    }

    /// The dot is over the middle of the frog, also where everything else is mirrored.
    @Test(arguments: [320, 375, 402, 440] as [CGFloat])
    func theQuestionStaysOnTheFrog(width: CGFloat) {
        let figure: CGFloat = 200
        let usual = SignFigure.x(.question, figure: figure, width: width, isMirrored: false)
        // Counted from the right there.
        let mirrored = SignFigure.x(.question, figure: figure, width: width, isMirrored: true)
        #expect(width - mirrored - figure == usual)
        #expect(SignFigure.x(.asleep, figure: figure, width: width, isMirrored: true) == Stage.margin)
    }

    /// The one button of the page is clear of those that float over the foot, and the sign gives way for it.
    @Test(arguments: phones)
    func theButtonIsFreeWhileThereIsASign(size: CGSize, safeTop: CGFloat) {
        for sign in [SceneSign.asleep, .dots] {
            for header in stride(from: CGFloat(28), through: 420, by: 14) {
                for button in [56, 90, 134] as [CGFloat] {
                    let layout = SceneLayout(
                        .waiting, sign: sign, size: size, safeTop: safeTop, header: header, rows: button,
                        hasLargeText: true)
                    guard layout.sign != nil else { continue }
                    let end = layout.stage.rim + SceneLayout.rowsTop + button
                    #expect(end <= size.height - 27 - 58, "\(size) \(header) \(button)")
                }
            }
        }
    }

    @Test func aButtonOfTheUsualSizeMovesNothing() {
        for (size, safeTop) in Self.phones {
            func layout(_ rows: CGFloat) -> SceneLayout {
                SceneLayout(.waiting, sign: .asleep, size: size, safeTop: safeTop, header: 134, rows: rows)
            }
            #expect(layout(0) == layout(56))
        }
    }

    @Test func theDotsBreatheBetweenWholeAndPale() {
        #expect(abs(SignFigure.dotsOpacity(at: 0) - 1) < 0.001)
        #expect(abs(SignFigure.dotsOpacity(at: 1.1) - 0.35) < 0.001)
        #expect(abs(SignFigure.dotsOpacity(at: 2.2) - 1) < 0.001)
    }
}
