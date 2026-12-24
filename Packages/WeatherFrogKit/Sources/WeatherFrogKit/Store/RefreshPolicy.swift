import Foundation

/// How closely somebody is looking at the weather.
public enum Attention: Sendable, Hashable {
    /// In front of the person, who is using the app.
    case front
    /// On screen beside whatever the person is using.
    case visible
    case hidden
}

/// When a screen wakes up and whether it then asks for weather.
/// Expired parts must already be dropped from what is handed in.
///
/// Rules: nobody looking, no request. A wake always lies in the future, so no chain of wakes
/// can turn into a stream of requests.
public enum RefreshPolicy {
    /// The soonest a screen in front asks again for a part that is missing.
    public static let retryInterval: TimeInterval = 60
    /// How often a screen that is only visible asks.
    public static let visibleInterval: TimeInterval = 30 * 60

    /// Whether to ask now, after a part has expired or the screen came back into sight.
    /// - Parameter lastAsk: when this screen last asked, whether or not an answer came.
    public static func shouldAsk(attention: Attention, hasHours: Bool, lastAsk: Date?, now: Date) -> Bool {
        switch attention {
        case .front: true
        case .visible: !hasHours || lastAsk.map { now.timeIntervalSince($0) >= visibleInterval } ?? true
        case .hidden: false
        }
    }

    /// When to look again, or `nil` when there is nothing to wait for.
    /// - Parameters:
    ///   - nextExpiry: when the first part on screen expires. It must go then, whoever is looking.
    ///   - isComplete: no part is missing.
    public static func wake(
        attention: Attention, nextExpiry: Date?, isComplete: Bool, lastAsk: Date?, now: Date
    ) -> Date? {
        // A part is missing because asking failed, so it is worth asking for again before the next expiry.
        let soonest = now.addingTimeInterval(retryInterval)
        let retry: Date? = switch attention {
        case _ where isComplete: nil
        case .front: soonest
        case .visible: max(lastAsk?.addingTimeInterval(visibleInterval) ?? soonest, soonest)
        case .hidden: nil
        }
        return [nextExpiry, retry].compactMap(\.self).min()
    }

    /// When to ask again after a failure that left nothing to show, or `nil` while nobody is looking.
    /// A computer often wakes up before its network does, and nobody should have to press a key then.
    /// `ForecastProvider` leaves a service that refuses alone for longer each time, so this may be short.
    public static func retry(after error: ForecastError, attention: Attention, failedAt: Date) -> Date? {
        switch attention {
        case .hidden: nil
        case .front: failedAt.addingTimeInterval(retryInterval)
        // Without a network nothing reaches the service, so trying costs nothing.
        case .visible: failedAt.addingTimeInterval(error == .offline ? retryInterval : visibleInterval)
        }
    }
}
