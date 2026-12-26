import SwiftUI

/// The settings on a phone's raised sheet, with the way to about, licence and credits on the same sheet.
/// For now with the contents of the old pages.
struct SettingsPage: View {
    let window: WindowState
    let credit: CreditModel
    let palette: Palette
    let close: () -> Void

    var body: some View {
        let step = window.settingsStep
        RaisedPage(
            title: title(step), palette: palette, back: step.back.map { up in { window.settingsStep = up } },
            scrolls: step != .settings, close: close
        ) {
            switch step {
            case .settings: SettingsRows(window: window, palette: palette)
            case .about:
                AboutContent(credit: credit) { page in
                    window.settingsStep = page == .licence ? .licence : .credits
                }
                .padding(20)
            case .licence: LicenceContent().padding(20)
            case .credits: CreditsContent(credit: credit).padding(20)
            }
        }
        // Each page starts at its top, with its title read out.
        .id(step)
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
    let window: WindowState
    let palette: Palette

    var body: some View {
        Group {
            #if os(iOS)
            // The largest text chooses its units on a page behind.
            NavigationStack {
                form
                    .toolbarVisibility(.hidden, for: .navigationBar)
                    .containerBackground(.clear, for: .navigation)
            }
            #else
            form.formStyle(.grouped)
            #endif
        }
        .padding(.top, SheetMotion.fade.upperBound)
    }

    private var form: some View {
        Form {
            UnitSettingsSection()
                .listRowBackground(Color(palette.well).opacity(palette.wellOpacity))
            Button("About WeatherFrog") { window.settingsStep = .about }
                .buttonStyle(RowButtonStyle(palette: palette, trailing: "chevron.forward"))
                .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
    }
}
