import Foundation

/// The sun at solar noon or solar midnight.
public struct SolarPosition: Sendable, Hashable {
    public let time: Date
    /// Degrees above the horizon (negative below).
    public let discCentreElevation: Double?
    /// Whether the sun is above the horizon at that moment.
    public let isVisible: Bool
}
