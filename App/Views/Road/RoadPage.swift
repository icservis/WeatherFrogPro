import SwiftUI
import WeatherFrogKit

extension EnvironmentValues {
    /// Whose weather it is, for the pages that take nothing but their values.
    @Entry var weatherCredit: CreditModel.Credit = .unavailable
    /// For the search of the road. `nil` also when the list could not be read.
    @Entry var towns: TownList?
}

/// The page "Weather on the road" in whatever window it is shown. It needs the whole of it, under the bars too.
///
/// Drawn from plain values alone, so that pictures need no model. The environment has the credit of the weather and the
/// towns.
struct RoadPage: View {
    let state: RoadPageState
    let actions: RoadActions

    @Environment(\.weatherCredit) private var credit
    @Environment(\.towns) private var towns

    var body: some View {
        // With the keyboard, which is more than the system's bar at the foot.
        GeometryReader { space in
            let foot = space.safeAreaInsets.bottom
            // Without it: the keyboard covers the page and moves nothing.
            GeometryReader { space in
                RoadPhonePage(
                    state: state, actions: actions, credit: credit, towns: towns, window: Self.stage(of: space))
                    .ignoresSafeArea()
            }
            .ignoresSafeArea(.keyboard)
            .transformEnvironment(\.keyboardOnSheet) { if foot > 40 { $0 = foot } }
        }
    }

    private static func stage(of space: GeometryProxy) -> RoadStage {
        let (size, insets) = (space.size, space.safeAreaInsets)
        #if os(macOS)
        let isMac = !isPadSample
        #else
        let isMac = false
        #endif
        return RoadStage(
            size: CGSize(
                width: size.width + insets.leading + insets.trailing, height: size.height + insets.top + insets.bottom),
            safeTop: insets.top, safeBottom: insets.bottom,
            safeSides: PageSides(leading: insets.leading, trailing: insets.trailing), isMac: isMac)
    }

    /// `-asPad YES` on the Mac, for pictures of an iPad's measures.
    private static var isPadSample: Bool {
        #if DEBUG && os(macOS)
        UserDefaults.standard.bool(forKey: "asPad")
        #else
        false
        #endif
    }
}
