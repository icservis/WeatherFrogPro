import SwiftUI

/// What is there on a phone before the places are read, for a blink: the sky of a page whose weather is on its
/// way. The launch screen has its middle colour, `LaunchSky`. Neither can know that there is no place yet, so
/// the very first start goes from here to the blue of its page.
struct OpeningSky: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SkyView(fields: Palette.off(isDark: colorScheme == .dark).sky, ratio: 1)
            .ignoresSafeArea()
    }
}
