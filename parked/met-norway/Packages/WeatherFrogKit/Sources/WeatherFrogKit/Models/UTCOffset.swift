import Foundation

/// A difference from UTC in whole minutes, written `+01:00`.
public struct UTCOffset: Sendable, Hashable {
    public let minutes: Int

    public init?(minutes: Int) {
        // The range the proxy accepts, which covers every real time zone.
        guard (-12 * 60...14 * 60).contains(minutes) else { return nil }
        self.minutes = minutes
    }

    /// The offset in force in `timeZone` at `date`.
    public init(_ timeZone: TimeZone, at date: Date) {
        minutes = timeZone.secondsFromGMT(for: date) / 60
    }

    var text: String {
        let total = abs(minutes)
        let hours = total / 60
        let rest = total % 60
        let sign = minutes < 0 ? "-" : "+"
        return "\(sign)\(hours < 10 ? "0" : "")\(hours):\(rest < 10 ? "0" : "")\(rest)"
    }
}
