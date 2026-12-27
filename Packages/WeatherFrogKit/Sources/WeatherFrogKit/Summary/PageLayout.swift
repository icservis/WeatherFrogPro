/// How the pages are arranged, decided by the room they have and never by the device.
public enum PageLayout: Sendable, Hashable {
    /// Low and wide, as a phone on its side: only the chart.
    case chart
    case phone
    /// One sky and one sheet, with the places behind a button.
    case column
    /// The places stand open at the left.
    case places

    /// - Parameter hasLargeText: an accessibility text size, which columns need more room for.
    public init(width: Double, height: Double, hasLargeText: Bool) {
        // The tallest phone on its side is a closed iPhone Duo, 466. A Mac window is 480 at least.
        if height < 480, width > height {
            self = .chart
        } else if width >= 1000 {
            self = hasLargeText ? .column : .places
        } else if width >= 680, !hasLargeText {
            self = .column
        } else {
            // Also when the width is not a number.
            self = .phone
        }
    }
}
