#if DEBUG
import Foundation
import WeatherFrogKit

/// `-mapGround YES` shows what lies on the map on a plain ground, where it would stand on the map as it was opened:
/// Apple's map is in none of the pictures that the Mac app draws of itself, nor are the marks on it.
struct MapGround: Hashable {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "mapGround") }

    let start: Coordinate
    /// The point on the map where that lies.
    let middle: CGPoint
    let pointsPerDegree: Double

    /// MapKit draws the world as Mercator did, on a sphere.
    func point(of coordinate: Coordinate) -> CGPoint {
        func height(_ latitude: Double) -> Double { log(tan(.pi / 4 + latitude * .pi / 360)) * 180 / .pi }
        return CGPoint(
            x: middle.x + (coordinate.longitude - start.longitude) * pointsPerDegree,
            y: middle.y - (height(coordinate.latitude) - height(start.latitude)) * pointsPerDegree)
    }
}
#endif
