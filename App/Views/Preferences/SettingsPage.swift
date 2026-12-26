import SwiftUI
import WeatherFrogKit

/// The settings on a sheet, with the way to about, licence and credits on the same sheet.
struct SettingsPage: View {
    let services: AppServices
    let window: WindowState
    /// `nil` without weather.
    let moment: Moment?
    let palette: Palette
    let close: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let step = window.settingsStep
        let sample = moment?.unitSample
        RaisedPage(
            title: title(step), isName: step == .about, palette: palette,
            back: step.back.map { up in { window.settingsStep = up } },
            showsWeather: step == .settings && sample != nil, close: close
        ) {
            Group {
                switch step {
                case .settings:
                    SettingsRows(services: services, window: window, sample: sample, palette: palette)
                case .about:
                    AboutContent(credit: services.credit, palette: palette) { page in
                        window.settingsStep = page == .licence ? .licence : .credits
                    }
                case .licence: LicenceContent(palette: palette)
                case .credits: CreditsContent(credit: services.credit, palette: palette)
                }
            }
            .padding(.horizontal, Stage.margin)
            .padding(.top, top(step))
        }
        // Each page starts at its top, with its title read out.
        .id(step)
    }

    /// More air over a heading than over a text. The largest title moves with the page and needs its own under it.
    private func top(_ step: SettingsStep) -> CGFloat {
        if typeSize.isAccessibilitySize { return 40 }
        return switch step {
        case .settings, .credits: 26
        case .about, .licence: 20
        }
    }

    private func title(_ step: SettingsStep) -> Text {
        switch step {
        case .settings: Text("Settings")
        case .about: Text(verbatim: "WeatherFrog")
        case .licence: Text(AboutPage.licence.title)
        case .credits: Text(AboutPage.credits.title)
        }
    }
}

private struct SettingsRows: View {
    let services: AppServices
    let window: WindowState
    let sample: UnitSample?
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            UnitTiles(sample: sample, palette: palette)
                .padding(.bottom, 30)
            SettingsSwitches(alerts: services.alerts, sounds: services.sounds, palette: palette)
            Button { window.settingsStep = .about } label: {
                Text("About WeatherFrog").sheetText(.body, .medium)
            }
            .buttonStyle(RowButtonStyle(palette: palette, trailing: "chevron.forward"))
            if sample != nil {
                WeatherCreditView(credit: services.credit.credit, palette: palette)
                    .padding(.top, 18)
            }
        }
    }
}

extension Moment {
    /// `nil` when nothing is known that could stand in the tiles.
    var unitSample: UnitSample? {
        let sample = UnitSample(headline: headline, days: days.compactMap(\.forecast))
        return sample.isEmpty ? nil : sample
    }
}
