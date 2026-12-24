import Observation
import WeatherFrogKit

/// What one window is doing, shared with its menu commands.
@MainActor @Observable
final class WindowState {
    var isFinding = false
    var isShowingSettings = false
    var attention = Attention.hidden
}
