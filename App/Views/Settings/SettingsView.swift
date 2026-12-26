import SwiftUI
import WeatherFrogKit

#if os(macOS)
/// The Mac's settings window, under the sky of the place that the front window shows.
struct SettingsView: View {
    let services: AppServices

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    /// Of what lies on the paper. The window is as high as that needs.
    @State private var height: CGFloat = 352

    private static let width: CGFloat = 640
    private static let rim: CGFloat = 108

    var body: some View {
        // The value of now goes when the hour turns.
        TimelineView(QuarterHours()) { context in
            let moment = services.windows.front.flatMap {
                Moment(weather: $0, credit: services.credit.credit, now: context.date + AppClock.offset)
            }
            let palette = Palette(
                moment?.scenery?.backdrop ?? .sun, isDark: colorScheme == .dark,
                hasIncreasedContrast: contrast == .increased)
            let size = CGSize(width: Self.width, height: min(Self.rim + height, most))
            PanelWindow(size: size, rim: Self.rim, title: Text("Settings"), palette: palette) {
                ScrollView {
                    rows(moment, palette)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .plainScrollEdge()
            }
        }
        // The answer may have changed in the system's settings, and no other window may be there to notice.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await services.alerts.review() }
        }
        .task { await services.alerts.review() }
    }

    private var most: CGFloat { (NSScreen.main?.visibleFrame.height ?? 900) * 0.8 }

    private func rows(_ moment: Moment?, _ palette: Palette) -> some View {
        let sample = moment?.unitSample
        return VStack(alignment: .leading, spacing: 0) {
            UnitTiles(sample: sample, palette: palette, isPanel: true)
                // As far beyond the margin as the words are inside their tile.
                .padding(.trailing, -14)
                .padding(.bottom, 20)
            SettingsSwitches(alerts: services.alerts, sounds: services.sounds, palette: palette, isPanel: true)
            if sample != nil {
                WeatherCreditView(credit: services.credit.credit, palette: palette)
                    #if SAMPLE_WEATHER
                    .overlay { SampleLabel() }
                    #endif
                    .padding(.top, 12)
            }
        }
        .padding(.horizontal, PanelTitle.margin)
        .padding(.top, 22)
        .padding(.bottom, 21)
    }
}
#else
/// The settings over a wide window. A phone-sized one raises the same page on a sheet of its own.
struct SettingsSheet: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        TimelineView(QuarterHours()) { context in
            let moment = Moment(
                weather: weather, credit: services.credit.credit, now: context.date + AppClock.offset)
            let palette = Palette(
                moment?.scenery?.backdrop ?? .cloud, isDark: colorScheme == .dark,
                hasIncreasedContrast: contrast == .increased)
            SettingsPage(services: services, window: window, moment: moment, palette: palette) {
                window.isShowingSettings = false
            }
            .foregroundStyle(Color(palette.ink))
            .tint(Color(palette.blue))
            .background(alignment: .top) {
                LinearGradient(
                    colors: [Color(palette.lit), Color(palette.paper)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 300)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Color(palette.paper))
                    .ignoresSafeArea()
            }
        }
    }
}
#endif
