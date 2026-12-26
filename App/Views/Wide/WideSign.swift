import SwiftUI

/// What stands in the place of the number while there is no weather.
struct WideSign: View {
    let sign: SceneSign
    let stage: WideStage
    let frogX: CGFloat
    let palette: Palette
    let isResting: Bool

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let stand = WideSignStand(sign, on: stage, frogX: frogX, isMirrored: layoutDirection == .rightToLeft)
        ZStack(alignment: .topLeading) {
            if let figure = stand.figure {
                WideFigure(figure: figure, palette: palette)
            } else {
                Dots(height: SignFigure.dotsCap, palette: palette, isResting: isResting)
                    .scaleEffect(stand.size.height / SignFigure.dotsCap, anchor: .topLeading)
            }
        }
        .offset(x: stand.origin.x, y: stand.origin.y)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
