import Foundation

/// A part of a forecast and the time until which it may be kept and shown.
/// Apple allows weather data to be stored only for a short time, so every part carries its own limit. The one exception
/// is `WidgetTimeline.carry`.
public struct Expiring<Value: Sendable & Hashable & Codable>: Sendable, Hashable, Codable {
    public let value: Value
    public let expires: Date

    public init(_ value: Value, expires: Date) {
        self.value = value
        self.expires = expires
    }

    public func isExpired(at date: Date) -> Bool { date >= expires }
}
