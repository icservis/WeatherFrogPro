import Foundation

/// A warning from a national weather service. Its text must be shown unaltered,
/// with the name of the agency and the link.
public struct OfficialWarning: Sendable, Hashable, Codable, Identifiable {
    public enum Severity: String, Sendable, Hashable, Codable, CaseIterable {
        case minor, moderate, severe, extreme, unknown
    }

    public let agency: String
    public let summary: String
    public let region: String?
    public let severity: Severity
    public let detailsURL: URL

    /// Two warnings may share one details page, so the link alone is not enough.
    public var id: Self { self }

    public init(agency: String, summary: String, region: String?, severity: Severity, detailsURL: URL) {
        self.agency = agency
        self.summary = summary
        self.region = region
        self.severity = severity
        self.detailsURL = detailsURL
    }
}

/// No warnings and no warning service look the same in a list, so the difference is kept.
public struct WarningReport: Sendable, Hashable, Codable {
    public enum Coverage: String, Sendable, Hashable, Codable, CaseIterable {
        case available, temporarilyUnavailable, unsupported, unknown
    }

    public let coverage: Coverage
    public let warnings: [OfficialWarning]

    public init(coverage: Coverage, warnings: [OfficialWarning]) {
        self.coverage = coverage
        self.warnings = warnings
    }
}
