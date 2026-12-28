#if os(macOS)
import SwiftUI
import WeatherFrogKit

/// One of the Mac's small windows: a sky up to the window's edge, and a sheet of paper before it, held by the
/// frog where he is not in the window beside it.
struct PanelWindow<Rows: View>: View {
    let size: CGSize
    let rim: CGFloat
    /// The width of the frog.
    var frog: CGFloat?
    /// On the sky.
    var title: Text?
    let palette: Palette
    /// Without one the sky has only colours.
    var weather: SkyWeather?
    @ViewBuilder let rows: Rows

    /// The window adds its title bar to the height of what is in it.
    @State private var bar: CGFloat = 32
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack(alignment: .topLeading) {
            sky
            if let title {
                PanelTitle(text: title)
                    .foregroundStyle(Color(palette.words))
                    .offset(x: PanelTitle.margin, y: 56)
            }
            SheetPaper(size: CGSize(width: size.width, height: size.height - rim), palette: palette) {
                if let frog {
                    EdgeFrogShadow(isAwake: true, size: picture(frog), palette: palette)
                        .offset(x: (size.width - frog) / 2 + 9, y: 10 - chin(frog))
                }
            }
            .offset(y: rim)
            .accessibilityHidden(true)
            rows
                .foregroundStyle(Color(palette.ink))
                .frame(width: size.width, height: size.height - rim, alignment: .topLeading)
                .clipShape(.rect(
                    topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
                .offset(y: rim)
            if let frog {
                LivingFrog(mood: .awake, size: picture(frog))
                    .offset(x: (size.width - frog) / 2, y: rim - chin(frog))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(Color(palette.paper))
        .ignoresSafeArea()
        .frame(width: size.width, height: size.height - bar)
        // None at all is a view that does not reach the bar yet: to follow that would never come to rest.
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { if $0 > 0 { bar = $0 } }
        .modifier(SkyToTheTop())
    }

    /// A low window sees a sky from farther away: composed twice as large and painted for half of it. Of a closed one
    /// it sees the upper part, for a cover as low as the window would come again beside itself.
    @ViewBuilder private var sky: some View {
        let height = rim + Stage.corner
        if let weather {
            let isClosed = WideColors.cover(weather, isDark: false) != nil
            let land = isClosed ? max(2 * rim, size.width) : 2 * rim
            SkyStill(
                weather: weather,
                room: SkyRoom(size: CGSize(width: 2 * size.width, height: land + 2 * Stage.corner), rim: land),
                isDark: colorScheme == .dark)
                .environment(\.displayScale, displayScale / 2)
                .scaleEffect(0.5, anchor: .topLeading)
                .frame(width: size.width, height: height, alignment: .topLeading)
        } else {
            SkyView(fields: SkyTones(SkyWeather(), isDark: colorScheme == .dark).fields, ratio: height / rim)
                .frame(height: height)
        }
    }

    private func picture(_ width: CGFloat) -> CGSize {
        CGSize(width: width, height: width * Stage.frogPicture.height / Stage.frogPicture.width)
    }

    private func chin(_ width: CGFloat) -> CGFloat { Stage.frogChin * width / Stage.frogPicture.width }
}

/// The licence and the credits: paper from edge to edge, the title over the text.
struct PaperWindow<Rows: View>: View {
    let title: Text
    @ViewBuilder let rows: (Palette) -> Rows

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        // As the about window, from which they open.
        let palette = Palette(.sun, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PanelTitle(text: title)
                rows(palette)
            }
            .padding(.horizontal, PanelTitle.margin)
            .padding(.top, 4)
            .padding(.bottom, 28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color(palette.ink))
        .background { Color(palette.paper).ignoresSafeArea() }
        .modifier(SkyToTheTop())
    }
}

struct PanelTitle: View {
    let text: Text

    static let margin: CGFloat = 28

    var body: some View {
        text
            .font(.system(size: 28, weight: .semibold))
            .tracking(-0.7)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
#endif
