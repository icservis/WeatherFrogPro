import SwiftUI

extension View {
    /// Shows the widgets at their real sizes instead of this view when the app is started with
    /// `-showWidgetGallery YES`.
    ///
    /// Further arguments: `-widgetState sun|heat|rain|clearNight|frost|severe|expired|noPlace` or any other mood
    /// (`warning` for frost with an official warning, `carried` for the forecast of a night seen the next morning,
    /// `longWarning`, `longName` and `carriedLongName` for long words), else all of them;
    /// `-widgetMode full|tinted|clear|standBy`, `-widgetSizes iPhone|mac|smallest|iPadMini`,
    /// `-widgetScheme light|dark`, `-widgetTypeSize xxxLarge|accessibility1` and so on.
    /// `-skyWeather "word:snow,degrees:-12"` changes the weather of every state.
    /// Only builds with sample weather have a gallery, and only they hold the widgets' views.
    @ViewBuilder func widgetGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showWidgetGallery") {
            WidgetGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}
