import CoreGraphics
import MapKit
import Testing
import WeatherFrogKit

struct RoadCameraTests {
    static let stages = [
        RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34),
        RoadStage(size: CGSize(width: 375, height: 667), safeTop: 20, safeBottom: 0),
        RoadStage(size: CGSize(width: 440, height: 956), safeTop: 62, safeBottom: 34),
        RoadStage(size: CGSize(width: 834, height: 1194), safeTop: 24, safeBottom: 20),
        RoadStage(size: CGSize(width: 1194, height: 834), safeTop: 24, safeBottom: 20),
        RoadStage(
            size: CGSize(width: 874, height: 402), safeTop: 0, safeBottom: 21,
            safeSides: PageSides(leading: 62, trailing: 62)),
    ]

    /// Where a map puts a point that shows a part of the world in a frame.
    private func shown(_ place: MKMapPoint, _ rect: MKMapRect, in frame: CGRect) -> CGPoint {
        CGPoint(
            x: frame.minX + (place.x - rect.minX) / rect.width * frame.width,
            y: frame.minY + (place.y - rect.minY) / rect.height * frame.height)
    }

    @Test(arguments: stages, RoadSamples.Length.allCases)
    func theMapFitsTheRoadWhereItBelongs(_ stage: RoadStage, _ length: RoadSamples.Length) throws {
        let road = try #require(RoadSamples.drive(length)).trip.road
        for rest in [RoadStage.Rest.low, .up] {
            let fit = RoadCamera.fit(road: road, here: nil, rest: rest, in: stage)
            let free = RoadCamera.free(edge: stage.edge(rest), in: stage), rect = RoadCamera.rect(fit, in: free)
            // As wide for its height as the frame, or the map would show more than asked for.
            #expect(abs(rect.width / rect.height - free.width / free.height) < 0.0001)
            for place in road.points {
                let onMap = shown(
                    MKMapPoint(CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)), rect,
                    in: free)
                let drawn = fit.point(of: place)
                #expect(hypot(onMap.x - drawn.x, onMap.y - drawn.y) < 0.01)
                #expect(stage.road(rest).insetBy(dx: -0.01, dy: -0.01).contains(onMap))
            }
            let end = RoadCamera.point(fit.world(of: road.points[road.points.count - 1]))
            #expect(hypot(shown(end, rect, in: free).x - fit.point(of: road.points[road.points.count - 1]).x, 0) < 0.01)
        }
    }

    /// SwiftUI leaves out what equals the last, and nobody sees the difference.
    @Test(arguments: stages)
    func aMapThatIsAskedAgainIsAskedForSomethingElse(_ stage: RoadStage) throws {
        let road = try #require(RoadSamples.drive(.long)).trip.road
        let fit = RoadCamera.fit(road: road, here: nil, rest: .low, in: stage)
        let free = RoadCamera.free(edge: stage.edge(.low), in: stage)
        let asked = (0...3).map { RoadCamera.rect(fit, in: free, again: $0) }
        for (index, rect) in asked.enumerated() {
            #expect(!asked[..<index].contains { MKMapRectEqualToRect($0, rect) })
            for place in road.points {
                let point = RoadCamera.point(fit.world(of: place)), drawn = fit.point(of: place)
                let onMap = shown(point, rect, in: free)
                #expect(hypot(onMap.x - drawn.x, onMap.y - drawn.y) < 1)
            }
        }
    }

    @Test(arguments: stages, RoadStage.Rest.allCases)
    func applesMarkStandsOverTheSheet(_ stage: RoadStage, _ rest: RoadStage.Rest) {
        let edge = stage.edge(rest), free = RoadCamera.free(edge: edge, in: stage), mark = stage.mark(edge: edge)
        #expect(free.contains(mark))
        if stage.arrangement == .beside {
            #expect(mark.minX > stage.sheet.minX + stage.sheet.width)
        } else {
            #expect(free.maxY < edge + 2 && mark.maxY < edge)
        }
        #expect(!stage.frogHead(edge: edge).intersects(mark))
        #expect(mark.minX - free.minX == 7 && free.maxY - mark.maxY == 5)
        // The system leaves its mark out where it has less.
        #expect(free.height >= 106)
    }

    @Test func aroundAPersonAreSixtyKilometers() throws {
        let stage = Self.stages[0], here = try #require(RoadSamples.here).coordinate
        let fit = RoadCamera.fit(road: nil, here: here, rest: .start, in: stage)
        let rect = RoadCamera.rect(fit, in: CGRect(origin: .zero, size: stage.size))
        let meters = rect.width * MKMetersPerMapPointAtLatitude(here.latitude)
        #expect(abs(meters - 60_000) < 500)
        let spot = shown(
            MKMapPoint(CLLocationCoordinate2D(latitude: here.latitude, longitude: here.longitude)), rect,
            in: CGRect(origin: .zero, size: stage.size))
        #expect(hypot(spot.x - 201, spot.y - 260) < 0.01)
    }

    @Test(arguments: stages, [RoadStage.Rest.start, .low])
    func bothEndsAreShownWhereTheRoadWillBe(_ stage: RoadStage, _ rest: RoadStage.Rest) throws {
        let drive = try #require(RoadSamples.drive()), points = drive.trip.road.points
        let ends = [points[0], points[points.count - 1]].compactMap {
            Coordinate(latitude: $0.latitude, longitude: $0.longitude)
        }
        let fit = RoadCamera.fit(road: nil, ends: ends, here: ends[0], rest: rest, in: stage)
        let frame = stage.road(rest)
        for end in ends {
            let point = fit.point(latitude: end.latitude, longitude: end.longitude)
            #expect(frame.insetBy(dx: -0.01, dy: -0.01).contains(point))
        }
        // The road is hardly longer than from end to end, so the map stays about as it is.
        let road = RoadCamera.fit(road: drive.trip.road, here: nil, rest: rest, in: stage)
        #expect((0.6...1.001).contains(road.scale / fit.scale))
        // Two that are as good as one do not end at a single house.
        let near = RoadCamera.fit(road: nil, ends: [ends[0], ends[0]], here: nil, rest: rest, in: stage)
        let across = stage.size.width / near.scale * 111_320 * cos(ends[0].latitude * .pi / 180)
        #expect(abs(across - 5_000) < 50)
    }

    @Test func withoutAPlaceItShowsEurope() {
        let stage = Self.stages[0], fit = RoadCamera.fit(road: nil, here: nil, rest: .start, in: stage)
        let world = fit.world(CGRect(origin: .zero, size: stage.size))
        #expect((60...70).contains(world.width) && (11...13).contains(world.midX))
    }

    @Test(arguments: [0, 360, -360])
    func whatTheMapShowsIsReadFromItsPartOfTheWorld(_ turn: Double) throws {
        let stage = Self.stages[0], road = try #require(RoadSamples.drive()).trip.road
        let fit = RoadFit(road, in: stage.road(.low)), frame = CGRect(x: 17, y: 0, width: 368, height: 551)
        let size = MKMapSize.world.width
        let shown = RoadCamera.rect(fit, in: frame).offsetBy(dx: turn / 360 * size, dy: 0)
        let seen = try #require(RoadCamera.fit(showing: shown, in: frame, start: fit.start))
        #expect(seen.isLike(fit, in: frame))
        for point in road.points {
            let (one, other) = (seen.point(of: point), fit.point(of: point))
            #expect(hypot(one.x - other.x, one.y - other.y) < 0.01)
        }
        #expect(!seen.isLike(RoadFit(road, in: stage.road(.up)), in: frame))
    }

    @Test func aMapWithoutASizeShowsNothing() {
        #expect(RoadCamera.fit(showing: MKMapRect(), in: CGRect(x: 0, y: 0, width: 368, height: 551), start: 0) == nil)
    }

    @Test func aRoadOverTheDateLineGoesTheShortWay() throws {
        let road = try #require(Road(
            track: [(-17, 178), (-17.5, 179.5), (-18, -179), (-18.2, -178)], length: 450_000, duration: 20_000))
        let frame = CGRect(x: 70, y: 140, width: 262, height: 300), fit = RoadFit(road, in: frame)
        #expect(road.points.map { fit.world(of: $0).x } == [178, 179.5, 181, 182])
        let across = road.points.map { fit.point(of: $0).x }
        #expect(across == across.sorted() && abs(across[3] - across[0] - 262) < 0.01)
    }
}
