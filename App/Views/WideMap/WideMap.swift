import SwiftUI
import WeatherFrogKit

/// A place marked by hand, in the place of the page: the title on its sky, and the map on its sheet, which the frog
/// holds. The page brings the button that closes it.
struct WideMap: View {
    let services: AppServices
    let window: WindowState
    /// The middle of the map at first.
    let start: Coordinate?
    /// The page's, with the window's size.
    let stage: WideStage
    let palette: Palette
    let mood: FrogMood
    let falling: Falling
    /// Nobody sees the rain then.
    let isCovered: Bool
    let isSeen: Bool
    let choose: (Place) -> Void

    @State private var titleHeight: CGFloat = 34
    @AccessibilityFocusState private var isTitleSpoken: Bool

    var body: some View {
        let map = WideMapStage(stage: stage, titleHeight: titleHeight)
        ZStack(alignment: .topLeading) {
            Text("Choose on a map")
                .wideText(.title, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
                .foregroundStyle(Color(palette.words))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleSpoken)
                .frame(width: map.titleWidth, alignment: .leading)
                .offset(x: stage.start, y: stage.wordsTop)
                .accessibilitySortPriority(2)
            if falling == .rain {
                Splashes(isCovered: isCovered, count: Int(stage.sheetWidth / 24))
                    .frame(width: stage.sheetWidth)
                    .offset(y: map.rim - Splashes.edge)
            }
            sheet(map)
                .offset(y: map.rim)
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(1)
            if let frog = map.frog {
                LivingFrog(mood: mood, isResting: isCovered, size: frog.size, sounds: services.sounds)
                    .offset(x: frog.minX, y: frog.minY)
            }
        }
        .frame(width: stage.sheetWidth, height: stage.height, alignment: .topLeading)
        .task {
            // Not before it has come in the place of the page.
            try? await Task.sleep(for: .milliseconds(400))
            isTitleSpoken = true
        }
    }

    private func sheet(_ map: WideMapStage) -> some View {
        PinMap(
            services: services, window: window, start: start, palette: palette, isSeen: isSeen, wide: map,
            choose: choose)
            .overlay(alignment: .topLeading) {
                if let frog = map.frog {
                    let scale = frog.width / 320
                    EdgeFrogShadow(isAwake: mood != .asleep, size: frog.size, palette: palette)
                        .offset(x: frog.minX + 9 * scale, y: frog.minY - map.rim + 10 * scale)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: stage.sheetWidth, height: max(0, map.sheet))
            // For as long as the map is still empty.
            .background(Color(palette.paper))
            .clipShape(.rect(topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
            .foregroundStyle(Color(palette.ink))
            .tint(Color(palette.blue))
            .overlay(alignment: .top) {
                if falling == .snow {
                    LyingSnow(isWide: true).frame(width: stage.sheetWidth).offset(y: -LyingSnow.edge)
                }
            }
    }
}
