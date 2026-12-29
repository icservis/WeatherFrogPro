import Foundation
import Testing
import WeatherFrogKit

/// The windows of `WideWindow` with what the drawing of the map has in them, measured.
struct WideMapWindow: Sendable, CustomTestStringConvertible {
    let name: String
    let rim, frogX, panel, field: CGFloat

    var testDescription: String { name }
    var stage: WideStage { WideWindow.all.first { $0.name == name }!.stage }

    static let all = [
        WideMapWindow(name: "iPad 1194 x 834", rim: 128, frogX: 570, panel: 192, field: 320),
        WideMapWindow(name: "iPad 834 x 1194", rim: 128, frogX: 512, panel: 192, field: 320),
        WideMapWindow(name: "iPad 744 x 1133", rim: 128, frogX: 430, panel: 192, field: 297.6),
        WideMapWindow(name: "Mac 980 x 760", rim: 150, frogX: 658, panel: 178, field: 320),
        WideMapWindow(name: "Mac 1440 x 900", rim: 128, frogX: 816, panel: 178, field: 320),
        WideMapWindow(name: "Mac 680 x 760", rim: 150, frogX: 366, panel: 178, field: 272),
        WideMapWindow(name: "Duo open 951 x 669", rim: 128, frogX: 545, panel: 192, field: 320),
    ]
}

struct WideMapStageTests {
    /// Every window that can have the page of a wide one, from the lowest a Mac allows.
    static let windows: [WideStage] = [680, 744, 834, 980, 1000, 1194, 1440, 2560].flatMap { width in
        [480, 640, 760, 1000, 1366].flatMap { height in
            [false, true].map { isMac in
                WideStage(size: CGSize(width: width, height: height), hasPlacesOpen: width >= 1000, isMac: isMac)
            }
        }
    }

    private func stand(_ map: WideMapStage, content: CGFloat = 900, keyboard: CGFloat = 0) -> MapFormStand {
        MapFormStand(content: content, map: map, keyboard: keyboard)
    }

    // MARK: As drawn

    @Test(arguments: WideMapWindow.all)
    func everythingStandsWhereItIsDrawn(window: WideMapWindow) throws {
        let map = WideMapStage(stage: window.stage)
        let frog = try #require(map.frog)
        #expect(map.rim == window.rim)
        #expect(frog.minX == window.frogX && frog.width == 230)
        // Drawn at 77.3 or 99.3, with the chin on the rim.
        #expect(abs(frog.minY - (window.rim - 50.7)) < 0.1 && abs(frog.height - 69.4) < 0.1)
        #expect(map.panelHeight == window.panel)
        #expect(abs(map.fieldWidth - window.field) < 0.1)
        // The title ends before the button that closes the map.
        #expect(map.stage.margin + map.titleWidth <= map.stage.page - map.stage.capsuleMargin - 44)
    }

    // MARK: The map's room

    @Test(arguments: windows)
    func theMapHasRoomInEveryWindow(stage: WideStage) {
        let map = WideMapStage(stage: stage)
        let stand = stand(map)
        #expect(stand.covered == map.panelHeight && stand.height == map.panelHeight && stand.lift == 0)
        // MapKit leaves its mark out where less than about 100 is free of padding.
        #expect(map.sheet - stand.covered - 18 >= 100)
        #expect(map.fieldWidth + 16 + map.buttonsWidth == map.inner)
        // "Pin" and "Show weather" as drawn in Czech.
        #expect(map.buttonsWidth >= 280)
    }

    /// Where MapKit draws on a Mac, measured in a map of 892 x 706 with 201 of padding at the foot: its mark at
    /// 19...69, "Legal" at 79...108 and 19...30 over the panel, the compass at 837...873 and 19...55 over it.
    @Test func applesMarkAndTheCompassHaveTheirRoom() throws {
        let stage = try #require(WideMapWindow.all.first).stage
        var mac = stage
        mac.isMac = true
        let map = WideMapStage(stage: mac)
        let stand = stand(map)
        let foot = map.sheet - stand.covered
        let mark = stand.applesMark(width: 892, isRightToLeft: false)
        #expect(mark.contains(CGRect(x: 79, y: foot - 30, width: 29, height: 11)))
        #expect(map.taken(covered: stand.covered, isRightToLeft: false).contains {
            $0.contains(CGRect(x: 837, y: foot - 55, width: 36, height: 36))
        })
        // From the right the compass is at 19, over "Legal", and the mark at 823.
        #expect(map.taken(covered: stand.covered, isRightToLeft: true).contains {
            $0.contains(CGRect(x: 19, y: foot - 55, width: 36, height: 36))
        })
        #expect(stand.applesMark(width: 892, isRightToLeft: true).minX <= 823)
    }

    @Test(arguments: windows, [false, true])
    func theMiddleIsClearOfAllThatLiesOnTheMap(stage: WideStage, isRightToLeft: Bool) {
        let map = WideMapStage(stage: stage)
        let stand = stand(map)
        let middle = stand.middle(width: stage.sheetWidth, bar: stage.bar, isRightToLeft: isRightToLeft)
        #expect(middle == CGPoint(x: stage.sheetWidth / 2, y: (map.sheet - map.panelHeight) / 2))
        #expect(!LabelSide.isPin(middle, on: stand.applesMark(width: stage.sheetWidth, isRightToLeft: isRightToLeft)))
        for room in map.taken(covered: stand.covered, isRightToLeft: isRightToLeft) {
            #expect(!LabelSide.isPin(middle, on: room))
        }
    }

    // MARK: Labels

    private static let towns: [(name: String, latitude: Double, longitude: Double)] = [
        ("Prague", 50.09, 14.42), ("Brno", 49.2, 16.61), ("Oslo", 59.91, 10.75), ("Reykjavík", 64.14, -21.9),
        ("Sevilla", 37.38, -5.97), ("Lisbon", 38.72, -9.14), ("Berlin", 52.52, 13.41), ("Athens", 37.98, 23.73),
        ("Vienna", 48.21, 16.37), ("Bratislava", 48.15, 17.11), ("Munich", 48.14, 11.58), ("Palermo", 38.12, 13.36),
    ]

    /// Whichever of the towns the map was opened over.
    @Test(arguments: windows, [false, true])
    func noLabelLiesOnAnythingOrIsCut(stage: WideStage, isRightToLeft: Bool) throws {
        let map = WideMapStage(stage: stage)
        let stand = stand(map)
        let width = stage.sheetWidth
        let foot = map.sheet - stand.covered
        let taken = map.taken(covered: stand.covered, isRightToLeft: isRightToLeft)
        let mark = stand.applesMark(width: width, isRightToLeft: isRightToLeft)
        for start in Self.towns {
            let ground = MapGround(
                start: try #require(Coordinate(latitude: start.latitude, longitude: start.longitude)),
                middle: stand.middle(width: width), pointsPerDegree: WideMapStage.pointsPerDegree)
            let spots = try Self.towns.map { town in
                PlaceSpot(
                    id: town.name,
                    point: ground.point(of: try #require(
                        Coordinate(latitude: town.latitude, longitude: town.longitude))),
                    label: CGSize(width: 60 + 8 * CGFloat(town.name.count), height: 29))
            }
            let sides = LabelSide.sides(of: spots, pin: nil, free: taken, mark: mark, width: width)
            var labels: [CGRect] = []
            for spot in spots {
                let x: CGFloat
                switch sides[spot.id] {
                case .trailing: x = spot.point.x + LabelSide.gap
                case .leading: x = spot.point.x - LabelSide.gap - spot.label.width
                default: continue
                }
                let frame = CGRect(
                    x: x, y: spot.point.y - spot.label.height / 2, width: spot.label.width, height: spot.label.height)
                #expect(frame.minX >= 0 && frame.maxX <= width)
                // Whole between the rim and the panel, or out of sight together with its place.
                #expect(frame.minY >= 0 ? frame.maxY <= foot || frame.minY >= map.sheet : frame.maxY <= 0)
                #expect(!(taken + [mark] + labels).contains { $0.intersects(frame) })
                labels.append(frame)
            }
        }
    }

    @Test func theDrawnPlacesHaveTheirLabelsOnAnIPad() throws {
        let map = WideMapStage(stage: try #require(WideMapWindow.all.first).stage)
        let stand = stand(map)
        let ground = MapGround(
            start: try #require(Coordinate(latitude: 50.09, longitude: 14.42)), middle: stand.middle(width: 892),
            pointsPerDegree: WideMapStage.pointsPerDegree)
        let sevilla = ground.point(of: try #require(Coordinate(latitude: 37.38, longitude: -5.97)))
        // 20.39 degrees to the west, and 17.6 to the south once they are drawn as Mercator did.
        #expect(abs(sevilla.x - 115.7) < 0.5 && abs(sevilla.y - 543.6) < 0.5)
        #expect(ground.point(of: ground.start) == ground.middle)
    }

    // MARK: The keyboard

    /// With the credit upright, without it on its side and on an open Duo.
    @Test(arguments: [
        (CGSize(width: 834, height: 1194), 313.0, 313.0), (CGSize(width: 744, height: 1133), 313, 313),
        (CGSize(width: 1194, height: 834), 404, 330), (CGSize(width: 951, height: 669), 290, 216),
    ])
    func thePanelStandsOnTheKeyboardAndTheMapStays(size: CGSize, keyboard: CGFloat, lift: CGFloat) {
        let map = WideMapStage(stage: WideStage(size: size, hasPlacesOpen: size.width >= 1000, isMac: false))
        let rest = stand(map)
        let typing = stand(map, keyboard: keyboard)
        #expect(typing.covered == rest.covered)
        #expect(typing.middle(width: 700) == rest.middle(width: 700))
        #expect(typing.height == 192 && typing.lift == lift)
        // The rows with the name end 110 under the edge of the panel.
        #expect(lift + 192 - 110 >= keyboard + 8)
    }

    /// Whatever height the window has: MapKit draws its mark only where enough of the map is free.
    @Test(arguments: [290.0, 313, 398, 404], [false, true])
    func theMapIsSeenWithApplesMarkOrNotAtAll(keyboard: CGFloat, hasLargeText: Bool) {
        for height in stride(from: 480.0, through: 1366, by: 3) {
            var stage = WideStage(size: CGSize(width: 1000, height: height), hasPlacesOpen: false, isMac: false)
            stage.hasLargeText = hasLargeText
            let map = WideMapStage(stage: stage)
            let typing = stand(map, keyboard: keyboard)
            let seen = map.sheet - typing.lift - typing.height
            #expect(seen == 0 || seen >= 112 + 18 || map.sheet < keyboard, "\(height)")
            #expect(seen <= 0 || typing.rise == typing.lift + typing.height - typing.covered, "\(height)")
        }
    }

    @Test func whereTheKeyboardLeavesLessThePanelScrolls() {
        let map = WideMapStage(stage: WideStage(
            size: CGSize(width: 834, height: 600), hasPlacesOpen: false, isMac: false))
        let typing = stand(map, keyboard: 313)
        #expect(typing.height == 159 && typing.lift == 313)
        #expect(stand(map, keyboard: 900).height == 0)
    }

    // MARK: The largest text

    @Test(arguments: [(1000.0, 760.0), (1194, 834), (1133, 744), (1366, 1024)], [34.0, 72, 144])
    func theLargestTextKeepsTheMap(size: (width: CGFloat, height: CGFloat), titleHeight: CGFloat) {
        var stage = WideStage(
            size: CGSize(width: size.width, height: size.height), hasPlacesOpen: false, isMac: false)
        stage.hasLargeText = true
        let map = WideMapStage(stage: stage, titleHeight: titleHeight)
        #expect(!map.hasRows && map.frog == nil)
        #expect(map.rim >= stage.wordsTop + titleHeight + 14)
        #expect(map.titleWidth >= 500)
        let rest = stand(map)
        #expect(rest.height <= stage.height / 2 && rest.height >= map.sheet / 3)
        #expect(map.sheet - rest.covered - 18 >= 100)
        // As high as what is in it, when that is less.
        #expect(stand(map, content: 200).height == 200)
        let typing = stand(map, keyboard: 398)
        #expect(typing.covered == rest.covered)
        #expect(typing.height <= map.sheet - 398 && typing.lift == 398)
    }

    // MARK: An open iPhone Duo

    @Test(arguments: [false, true])
    func theBarOfADuoCoversNothingThatIsRead(isRightToLeft: Bool) throws {
        let stage = try #require(WideMapWindow.all.last).stage
        let map = WideMapStage(stage: stage)
        let stand = stand(map)
        let middle = stand.middle(width: 951, bar: 84, isRightToLeft: isRightToLeft)
        #expect(middle.x == (isRightToLeft ? 517.5 : 433.5))
        // The whole of it, down to the foot.
        let bar = CGRect(x: isRightToLeft ? 0 : 867, y: 0, width: 84, height: map.sheet)
        #expect(map.taken(covered: stand.covered, isRightToLeft: isRightToLeft).contains(bar))
        #expect(map.stage.margin + map.inner == 835)
    }

    @Test func nothingThatIsReadStandsOnTheFold() throws {
        var stage = try #require(WideMapWindow.all.last).stage
        stage.fold = 475.5
        let map = WideMapStage(stage: stage)
        #expect(stage.margin + map.wordsWidth <= 455.5 && stage.margin + map.fieldWidth <= 455.5)
        // What is at the end is 230 wide in English and 255 in Czech.
        #expect(stage.page - stage.margin - 255 >= 495.5)
    }

    // MARK: The arrow keys

    @Test func theScaleStaysWhenTheMapIsMovedToAPole() {
        func perDegree(_ distance: Double, _ latitude: Double) -> Double { distance / cos(latitude * .pi / 180) }
        for (old, new) in [(50.0, 53.1), (53.1, 50), (0, 80), (-34, 64)] {
            let distance = MapStep.distance(5_476_000, from: old, to: new)
            #expect(abs(perDegree(distance, new) / perDegree(5_476_000, old) - 1) < 1e-9)
        }
    }

    @Test func aStepWithShiftIsLonger() {
        #expect(MapStep.way(x: -1, y: 0, isLong: false) == CGSize(width: -80, height: 0))
        #expect(MapStep.way(x: 0, y: 1, isLong: true) == CGSize(width: 0, height: 240))
    }

    /// The next key goes on from where the last one brings the map only while it is still going there. After that it
    /// may have been dragged.
    @Test func aKeyIsOnItsWayOnlyWhileTheMapMoves() {
        #expect(MapStep.isOnItsWay(after: .zero) && MapStep.isOnItsWay(after: .seconds(MapStep.duration)))
        #expect(!MapStep.isOnItsWay(after: .milliseconds(350)) && !MapStep.isOnItsWay(after: .seconds(60)))
    }

    @Test(arguments: [(50.0, 50.0), (84.0, 84.0), (84.5, 84.0), (90.0, 84.0), (-84.5, -84.0), (-90.0, -84.0)])
    func theKeysStopBeforeThePoles(asked: Double, reached: Double) {
        #expect(MapStep.latitude(asked) == reached)
    }
}

/// The pin is a point on the earth. In whichever window, it stands where that point is.
@MainActor
struct WideMapPinTests {
    @Test(arguments: WideMapWindow.all)
    func thePinStaysWhereItWasSetWhenTheWindowChanges(window: WideMapWindow) throws {
        let model = PinModel(
            places: PlacesModel(
                store: PlaceStore(file: FileManager.default.temporaryDirectory.appending(path: "wide-\(UUID()).json")),
                sample: PlaceBook()),
            towns: nil)
        model.mark(latitude: 47.8, longitude: 13.05)
        let marked = try #require(model.marked)
        let start = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        func ways(in stage: WideStage) -> CGSize {
            let map = WideMapStage(stage: stage)
            let middle = MapFormStand(content: 0, map: map, keyboard: 0)
                .middle(width: stage.sheetWidth, bar: stage.bar)
            let point = MapGround(start: start, middle: middle, pointsPerDegree: WideMapStage.pointsPerDegree)
                .point(of: marked)
            return CGSize(width: point.x - middle.x, height: point.y - middle.y)
        }
        let first = ways(in: try #require(WideMapWindow.all.first).stage)
        let now = ways(in: window.stage)
        #expect(abs(first.width - now.width) < 0.01 && abs(first.height - now.height) < 0.01)
        #expect(model.marked == Coordinate(latitude: 47.8, longitude: 13.05))
    }
}
