import SwiftUI
import WeatherFrogKit

#if os(macOS)
/// The Mac's settings window, under the sky of the place that the front window shows.
struct SettingsView: View {
    let services: AppServices

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weatherFormat) private var format
    /// Of what lies on the paper. The window is as high as that needs.
    @State private var height: CGFloat = 352

    private static let width: CGFloat = 640
    private static let rim: CGFloat = 108

    var body: some View {
        #if DEBUG
        let sheet = UserDefaults.standard.double(forKey: "asSheet")
        if sheet > 0, let weather = services.windows.front {
            PictureOfSheet(services: services, weather: weather, width: sheet)
        } else {
            panel
        }
        #else
        panel
        #endif
    }

    private var panel: some View {
        // The value of now goes when the hour turns.
        TimelineView(QuarterHours()) { context in
            let moment = services.windows.front.flatMap {
                Moment(weather: $0, credit: services.credit.credit, now: context.date + AppClock.offset)
            }
            let palette = Palette(
                moment?.scenery(format)?.backdrop ?? .sun, isDark: colorScheme == .dark,
                hasIncreasedContrast: contrast == .increased)
            let size = CGSize(width: Self.width, height: min(Self.rim + height, most))
            PanelWindow(
                size: size, rim: Self.rim, title: Text("Settings"), palette: palette,
                weather: moment?.skyWeather(format)
            ) {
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
                WeatherCreditView(credit: services.credit.credit, palette: palette, font: .system(size: 13))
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
#endif

#if os(iOS) || DEBUG
/// The settings over a wide window of an iPad. A phone-sized one raises the same page on a sheet of its own.
struct SettingsSheet: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weatherFormat) private var format

    var body: some View {
        TimelineView(QuarterHours()) { context in
            let moment = Moment(
                weather: weather, credit: services.credit.credit, now: context.date + AppClock.offset)
            // Without weather the colours of the page under it.
            let sky = moment.map { PageSky.weather($0.scenery(format)?.backdrop ?? .cloud) }
                ?? (weather.place == nil ? .weather(.sun) : .off)
            let palette = sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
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

#if os(macOS) && DEBUG
/// `-showPage settings -asSheet 540 -sheetStep about`: what the sheet of an iPad has on it, so wide, for pictures.
private struct PictureOfSheet: View {
    let services: AppServices
    let weather: WeatherModel
    let width: CGFloat

    @State private var window = WindowState()

    var body: some View {
        SettingsSheet(services: services, weather: weather, window: window)
            .frame(width: width)
            .clipShape(.rect(cornerRadius: 38))
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black.opacity(0.3))
            .ignoresSafeArea()
            .onAppear {
                let step = UserDefaults.standard.string(forKey: "sheetStep").flatMap(SettingsStep.init)
                window.settingsStep = step ?? .settings
            }
    }
}
#endif
