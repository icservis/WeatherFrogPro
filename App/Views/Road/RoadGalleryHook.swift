import SwiftUI

extension View {
    /// Shows the page "Weather on the road" as in the chosen drawing, three times side by side, instead of this view
    /// when the app is started with `-showRoadGallery YES`. A drawn ground stands in for the map.
    ///
    /// Further arguments: `-roadPage flow|slide|pair|states|open`, `-roadTrip short|normal|long`, `-roadDark YES`,
    /// `-roadSize 375x667` for all three, `-roadTop 20` and `-roadFoot 0` for what such a phone keeps at the top and at
    /// the foot, `-roadText drawn` for the smaller letters of the drawing, `-roadTypeSize accessibility5` (`xxxLarge`,
    /// `accessibility1`) for larger ones, `-roadMirrored YES` for a page that begins at the right. With `states` also
    /// `-roadStates coming,partly,warned` (or `known`, `tooFar`, `failed`, `locating`, `noLocation`, `finding`,
    /// `noRoad`, `offline`, `tooMany`, `unavailable`, `start`, `empty`, `typing`, `typingFrom`) and `-roadUp YES`.
    /// `-roadWords bud` types that, `-sampleKeyboard 313` keeps room for a keyboard, `-roadWarnings YES` opens the
    /// warnings, `-roadLeave 2026-12-29T19:30:00+01:00` leaves then. `open` shows the sheet on its way up, with
    /// `-roadContrast YES` for who wants more contrast.
    ///
    /// `-roadPage` with `low`, `up` or the name of a state shows that one page alone, as large as `-roadSize 1194x834`,
    /// with `-roadTop 24 -roadFoot 20`, `-roadSides 62` for what a phone on its side keeps there, and `-asPad YES` for
    /// the measures of an iPad on a Mac. A window as large takes a picture of nothing else,
    /// with `-snapshotBare YES` also of a size that the screen has no room for.
    /// Only builds with sample weather have it.
    @ViewBuilder func roadGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if RoadGallery.isOn { RoadGallery() } else { self }
        #else
        self
        #endif
    }
}
