import SwiftUI
import WeatherFrogKit

/// The sky over the whole window. It stands still when the page moves aside, and goes on behind the places and under
/// the sheet, where it can be seen beside round corners.
struct WideSky: View {
    let fields: [SkyField]
    let light: WideLight

    private static let columns = 13
    private static let near = 9
    private static let far = 3
    private static let rows = near + far

    var body: some View {
        let points = points
        MeshGradient(
            width: Self.columns, height: Self.rows, points: points,
            colors: points.map { point in
                let place = light.place(x: Double(point.x) * light.size.width, y: Double(point.y) * light.size.height)
                return Color(SkyField.light(of: fields, x: place.x, y: place.y))
            },
            smoothsColors: true, colorSpace: .device)
            .accessibilityHidden(true)
    }

    /// Close to each other down to the rim, where the colours change, and farther apart below it.
    private var points: [SIMD2<Float>] {
        let end = min(1, light.depth / light.size.height)
        let heights = (0..<Self.near).map { end * Double($0) / Double(Self.near - 1) }
            + (1...Self.far).map { end + (1 - end) * Double($0) / Double(Self.far) }
        return heights.flatMap { height in
            (0..<Self.columns).map { SIMD2(Float($0) / Float(Self.columns - 1), Float(height)) }
        }
    }
}

/// Where a point of the window lies in the sky's own measure. Over the page it is as on a phone: the last light stands
/// on the rim. Behind the places the day goes on down to the foot of the window.
struct WideLight: Sendable, Hashable {
    let size: CGSize
    /// The list, the page's beginning in the window and the page's width.
    let list, origin, sheet: CGFloat
    /// Where the sky ends for the page. Under a low rim it is not pushed together.
    let depth: CGFloat
    let isMirrored: Bool

    init(_ stage: WideStage, isMirrored: Bool) {
        size = stage.size
        list = stage.hasPlacesOpen || stage.isPushed ? stage.placesWidth : 0
        origin = stage.origin
        sheet = stage.sheetWidth
        depth = max(stage.rim, 262)
        self.isMirrored = isMirrored
    }

    /// 0 to 1 across the page and from the top down to the rim, as `SkyField` counts.
    func place(x: Double, y: Double) -> (x: Double, y: Double) {
        let lead = isMirrored ? size.width - x : x
        let down = y / depth
        let near = down > 1 ? 1 + (down - 1) * 0.12 : down
        let far = min(near, y / size.height)
        return ((isMirrored ? x : x - origin) / sheet, far + (near - far) * nearness(lead))
    }

    /// From 0 behind the list to 1 over the page.
    private func nearness(_ x: Double) -> Double {
        guard list > 0 else { return 1 }
        let start = list * 0.55
        let share = min(1, max(0, (x - start) / (list + WideStage.placesGap + 64 - start)))
        return share * share * (3 - 2 * share)
    }
}
