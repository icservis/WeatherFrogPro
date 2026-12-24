/// How the weather of one place is arranged, decided by the room it has and never by the device.
public enum DetailLayout: Sendable, Hashable {
    /// Low and wide, as a phone on its side: only the chart.
    case chart
    /// One page per day.
    case pages
    /// Everything on one screen, in columns.
    case wide

    /// - Parameter hasLargeText: an accessibility text size, which columns need more room for.
    public init(width: Double, height: Double, hasLargeText: Bool) {
        // The tallest phone on its side is a closed iPhone Duo, 466. A Mac window is 480 at least.
        if height < 480, width > height {
            self = .chart
        } else if width < 700 || (hasLargeText && width < 1000) {
            self = .pages
        } else {
            self = .wide
        }
    }
}
