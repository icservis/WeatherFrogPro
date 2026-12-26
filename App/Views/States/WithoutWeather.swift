import SwiftUI

/// The page of a place that has no weather to show: its name on the sky, and a sheet with what can be done,
/// held by the frog. For now as Today drew it.
struct WithoutWeather<Rows: View>: View {
    let name: String
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds
    @ViewBuilder let rows: Rows

    @State private var header: CGFloat = 82
    @State private var title = CGSize(width: 0, height: 26)
    @State private var saying = CGSize.zero
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            screen(Stage(
                size: CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom),
                safeTop: insets.top, header: header, title: title.height,
                hasLargeText: typeSize.isAccessibilitySize))
                .ignoresSafeArea()
        }
        .modifier(SkyToTheTop())
        .clockScheme(look.palette.clock)
    }

    private func screen(_ stage: Stage) -> some View {
        let motion = Motion(stage: stage)
        return ScrollView {
            VStack(spacing: 16) { rows }
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(look.palette.ink))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Stage.margin)
                // Clear of the frog's hands.
                .padding(.top, 62)
                .padding(.bottom, 126)
                .mask(alignment: .top) { RowFade(stage: stage) }
                .padding(.top, stage.rim)
                .frame(width: stage.size.width, alignment: .top)
                .frame(minHeight: stage.pageHeight, alignment: .top)
                .background(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        SkyView(fields: look.palette.sky, ratio: stage.skyHeight / stage.rim)
                            .frame(width: stage.size.width, height: stage.skyHeight)
                            .follows { motion.sky($0) }
                        TodayHeader(
                            name: name, words: nil, stage: stage, palette: look.palette, height: $header,
                            title: $title, saying: $saying)
                        SheetView(stage: stage, palette: sheetPalette, isFrogAwake: look.mood != .asleep)
                            .follows { motion.sheet($0) }
                    }
                }
                .overlay(alignment: .topLeading) {
                    TodayFrog(
                        mood: look.mood, window: window, sounds: sounds, hasWarnings: false, hasSnow: false,
                        stage: stage, palette: look.palette)
                }
                .rimPage()
        }
        .scrollTargetBehavior(RimStop(travel: stage.travel))
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .frame(width: stage.size.width, height: stage.size.height)
        .background(Color(look.palette.paper))
        .clipped()
    }

    private var sheetPalette: Palette {
        var palette = look.palette
        if window.isFrogOnSheet { palette.castOpacity = 0 }
        return palette
    }
}
