import Foundation

/// How many times in a row a widget got no new forecast. Kept in a small file, because the extension does not
/// live from one reload to the next.
public struct WidgetFailures: Sendable, Hashable, Codable {
    /// Widgets are reloaded side by side, and their failures count once, not once each.
    private static let sameTime: TimeInterval = 5 * 60

    public private(set) var count = 0
    private var last: Date?

    public init() {}

    public mutating func note(isAnswered: Bool, at now: Date) {
        guard !isAnswered else {
            self = WidgetFailures()
            return
        }
        // A date in the future, left by a wrong clock, does not stop the counting.
        if let last, (0..<Self.sameTime).contains(now.timeIntervalSince(last)) { return }
        count += 1
        last = now
    }

    /// Notes one answer in the file and gives back the new count. A file that cannot be read counts as none,
    /// and one that cannot be written only makes the next pause shorter.
    public static func note(isAnswered: Bool, at now: Date, in file: URL) -> Int {
        let stored = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
        var failures = stored ?? WidgetFailures()
        failures.note(isAnswered: isAnswered, at: now)
        if failures != stored {
            try? FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(failures).write(to: file, options: .atomic)
        }
        return failures.count
    }
}
