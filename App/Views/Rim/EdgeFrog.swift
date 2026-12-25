import SwiftUI

/// The frog who holds the upper edge of the sheet. `Motion.frog` puts his chin on it.
struct EdgeFrog: View {
    let isAwake: Bool
    let size: CGSize

    var body: some View {
        Image(isAwake ? .frogEdgeOpen : .frogEdgeAsleep)
            .resizable()
            .interpolation(.high)
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// His own shadow, for the sheet only.
struct EdgeFrogShadow: View {
    let isAwake: Bool
    let size: CGSize
    let palette: Palette

    var body: some View {
        Image(isAwake ? .frogEdgeOpen : .frogEdgeAsleep)
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(Color(palette.cast))
            .frame(width: size.width, height: size.height)
            .blur(radius: 5)
            .opacity(palette.castOpacity)
            .accessibilityHidden(true)
    }
}
