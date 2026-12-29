import CoreGraphics
import MapKit
import WeatherFrogKit

/// What the map has to show, and how much of its sides is kept free for Apple's mark.
enum RoadCamera {
    /// Across the window, while there is no road but a place where one is.
    static let around: Double = 60_000
    /// The same for two ends that are as good as one.
    private static let closest: Double = 5_000
    /// As `PinMap` begins without a place.
    private static let europe = (latitude: 50.0, longitude: 12.0, scale: 6.1)

    /// - Parameter ends: where one starts and where one goes, once both are known. The road will lie between them, so
    ///   that the map has little left to do when it comes.
    static func fit(
        road: Road?, ends: [Coordinate] = [], here: Coordinate?, rest: RoadStage.Rest, in stage: RoadStage,
        isMirrored: Bool = false
    ) -> RoadFit {
        let frame = stage.onScreen(stage.road(rest), isMirrored: isMirrored)
        if let road { return RoadFit(road, in: frame) }
        if let first = ends.first {
            return RoadFit(
                ends.map { ($0.latitude, $0.longitude) }, in: frame, upTo: scale(closest, at: first, in: stage))
        }
        let middle = stage.onScreen(CGRect(origin: stage.middle(rest), size: .zero), isMirrored: isMirrored).origin
        guard let here else {
            return RoadFit(
                latitude: europe.latitude, longitude: europe.longitude, at: middle, scale: europe.scale)
        }
        return RoadFit(
            latitude: here.latitude, longitude: here.longitude, at: middle, scale: scale(around, at: here, in: stage))
    }

    /// With so many meters across the window.
    private static func scale(_ meters: Double, at place: Coordinate, in stage: RoadStage) -> CGFloat {
        stage.size.width * max(1, 111_320 * cos(place.latitude * .pi / 180)) / meters
    }

    /// The part of the window that is not kept free. The map puts its mark into the lower corner of it, with 7 beside
    /// and 5 under it, and the part of the world that it tells is what lies in there. Nothing is kept free at the top:
    /// under the clock little is left while one types, and MapKit drops the mark where it has less than about 100.
    static func free(edge: CGFloat, in stage: RoadStage) -> CGRect {
        let mark = stage.mark(edge: edge), map = stage.map(edge: edge), side = mark.minX - 7 - map.minX
        return CGRect(x: map.minX + side, y: 0, width: map.width - 2 * side, height: mark.maxY + 5)
    }

    /// For a map that shows it all in such a frame.
    /// - Parameter again: how often it was asked before. A map that is asked for the same twice does nothing, so each
    ///   time it is a hair larger.
    static func rect(_ fit: RoadFit, in frame: CGRect, again: Int = 0) -> MKMapRect {
        let hair = 0.1 * CGFloat(again), world = fit.world(frame.insetBy(dx: hair, dy: hair))
        let start = point(world.origin), size = MKMapSize.world
        return MKMapRect(
            x: start.x, y: start.y, width: world.width / 360 * size.width, height: world.height / 360 * size.height)
    }

    /// And what a map shows that has this part of the world in such a frame. Places on the screen would not tell it: they
    /// are elsewhere while the page is still on its way up.
    /// - Parameter start: of the fit that this is compared with.
    static func fit(showing rect: MKMapRect, in frame: CGRect, start: Double) -> RoadFit? {
        let size = MKMapSize.world
        return RoadFit(
            start: start,
            world: CGRect(
                x: rect.minX / size.width * 360 - 180, y: rect.minY / size.height * 360 - 180,
                width: rect.width / size.width * 360, height: rect.height / size.height * 360),
            in: frame)
    }

    /// From the degrees of a `RoadFit`.
    static func point(_ world: CGPoint) -> MKMapPoint {
        MKMapPoint(
            x: (world.x + 180) / 360 * MKMapSize.world.width, y: (world.y + 180) / 360 * MKMapSize.world.height)
    }
}
