import SwiftUI
import WeatherFrogKit

/// The blue dot on its way along the road. Asked for its place in every frame.
struct RoadTravel: View, Animatable {
    /// How much of the road lies behind it.
    var share: Double
    let road: Road
    let fit: RoadFit
    let palette: Palette

    nonisolated var animatableData: Double {
        get { share }
        set { share = newValue }
    }

    var body: some View {
        RoadReadDot(palette: palette)
            .position(fit.point(of: road.point(at: share)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
