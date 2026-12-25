import SwiftUI
import WeatherFrogKit

/// The fields of light, sampled at the points of a mesh.
struct SkyView: View {
    let fields: [SkyField]
    /// Height of this view over the height down to the rim, which is where `y` is 1.
    let ratio: Double

    private static let columns = 5
    private static let rows = 7
    private static let points = (0..<rows).flatMap { row in
        (0..<columns).map { column in
            SIMD2(Float(column) / Float(columns - 1), Float(row) / Float(rows - 1))
        }
    }

    var body: some View {
        MeshGradient(
            width: Self.columns, height: Self.rows, points: Self.points,
            colors: Self.points.map { point in
                Color(SkyField.light(of: fields, x: Double(point.x), y: Double(point.y) * ratio))
            },
            smoothsColors: true, colorSpace: .device)
            .accessibilityHidden(true)
    }
}
