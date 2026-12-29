import SwiftUI
import WeatherFrogKit

/// The official warnings of a drive word for word, on the orange sheet that Today has for them, with the places each is
/// given for.
struct RoadWarningsSheet: ViewModifier {
    /// `nil` while the page shows none.
    let drive: RoadDrive?
    let credit: CreditModel.Credit
    let palette: Palette
    let window: WindowState
    @Binding var isShown: Bool

    /// Those that were there last, for the way down once they have run out.
    @State private var last: RoadWarningList?
    @State private var sounds = FrogSounds()

    func body(content: Content) -> some View {
        let list = drive.flatMap(RoadWarningList.init)
        let shown = list ?? last
        // The sheet stays, as that of Today does, but shows nothing that has run out.
        let isRenewing = list == nil && drive?.isRenewingWarnings == true
        let isOver = list == nil && !isRenewing
        content
            .raisedSheet(
                isPresented: isShown && !isOver,
                rim: WarningsRim.rim(count: shown?.warnings.count ?? 1, page: window.pageFrog?.stand.rim),
                look: PhoneLook(palette: palette.onWarning, mood: .awake), window: window, sounds: sounds,
                close: { isShown = false }
            ) {
                WarningsPage(
                    warnings: isRenewing ? [] : shown?.warnings ?? [], places: shown?.places ?? [:], credit: credit,
                    palette: palette.onWarning, close: { isShown = false })
            }
            .onChange(of: isOver, initial: true) { if isOver { isShown = false } }
            .onChange(of: list, initial: true) { if list != nil { last = list } }
    }
}
