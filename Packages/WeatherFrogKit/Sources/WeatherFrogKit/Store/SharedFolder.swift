import Foundation

/// The folder that app and widgets share, laid out like the one an app has for itself.
public struct SharedFolder: Sendable, Hashable {
    /// The one switch for the shared forecast, because the WeatherKit terms (attachment 8, 1.6) allow storing only
    /// for a while and to spare calls, and one call for app and widgets together is our reading of that.
    /// Switched off, a widget asks for itself.
    public static let sharesForecasts = true

    private let root: URL

    public init(_ root: URL) {
        self.root = root
    }

    /// Not a cache, and part of a backup.
    public func file(_ name: String) -> URL {
        root.appending(path: "Library/Application Support/\(name)", directoryHint: .notDirectory)
    }

    /// `nil` when forecasts are not shared.
    public func forecasts(_ name: String, areShared: Bool = SharedFolder.sharesForecasts) -> URL? {
        areShared ? root.appending(path: "Library/Caches/\(name)", directoryHint: .isDirectory) : nil
    }

    /// The shared file of that name. The first time it is a copy of the app's own one, which stays as it is.
    ///
    /// The own file is handed back when it is there but cannot be copied now, as on a locked device. An empty
    /// shared one would otherwise take its place for good. The next launch tries again.
    ///
    /// Nothing is copied when a damaged shared one was set aside: the own one is as old as the move by then, and
    /// would bring back places deleted since. The list starts empty, as it does without a shared folder.
    public func takeOver(_ own: URL) -> URL {
        let files = FileManager.default
        let shared = file(own.lastPathComponent)
        guard !files.fileExists(atPath: shared.path), !files.fileExists(atPath: PlaceStore.aside(shared).path),
              files.fileExists(atPath: own.path) else { return shared }
        // Under another name first, so that a copy that breaks off never passes for the file.
        let part = file(own.lastPathComponent + ".part")
        do {
            try files.createDirectory(at: part.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(contentsOf: own).write(to: part, options: .atomic)
            // Never writes over a file.
            try files.moveItem(at: part, to: shared)
            return shared
        } catch {
            return own
        }
    }
}
