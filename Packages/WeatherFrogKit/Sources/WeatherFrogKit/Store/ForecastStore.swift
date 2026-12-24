import Foundation

/// Keeps the last forecast of each place on disk, only until its parts expire.
public actor ForecastStore {
    /// Only files with this ending are ever read or deleted.
    private static let suffix = ".forecast.json"

    private let directory: URL
    private let maxEntries: Int

    public init(directory: URL, maxEntries: Int = 16) {
        self.directory = directory
        self.maxEntries = max(1, maxEntries)
    }

    /// The unexpired parts for a place. A missing or damaged file is a miss.
    func forecast(for place: Coordinate, at date: Date) -> Forecast? {
        prune(file(for: place), at: date)
    }

    /// Failing to write is ignored: the store only saves calls, the app works without it.
    func save(_ forecast: Forecast, at date: Date) {
        if let rest = forecast.unexpired(at: date) {
            write(rest, to: file(for: forecast.place))
        }
        tidy(at: date)
    }

    /// Whole hundredths of a degree, so the name never depends on the locale's decimal mark.
    private func file(for place: Coordinate) -> URL {
        let latitude = Int((place.latitude * 100).rounded())
        let longitude = Int((place.longitude * 100).rounded())
        return directory.appending(path: "\(latitude)_\(longitude)\(Self.suffix)", directoryHint: .notDirectory)
    }

    /// Reads a file and wipes what has expired from the disk too: Apple allows only short storage.
    /// A file with nothing left, or a damaged one, is deleted.
    private func prune(_ url: URL, at date: Date) -> Forecast? {
        // A file that cannot be opened now, as on a locked device, is left alone.
        guard let data = try? Data(contentsOf: url) else { return nil }
        let stored = try? JSONDecoder().decode(Forecast.self, from: data)
        guard let rest = stored?.unexpired(at: date) else {
            remove(url)
            return nil
        }
        if rest != stored { write(rest, to: url) }
        return rest
    }

    /// Prunes every file, then deletes the oldest ones over the limit.
    private func tidy(at date: Date) {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil)
        else { return }
        var alive: [(url: URL, fetchedAt: Date)] = []
        for url in contents where url.lastPathComponent.hasSuffix(Self.suffix) {
            if let rest = prune(url, at: date) {
                alive.append((url, rest.fetchedAt))
            }
        }
        alive
            .sorted { $0.fetchedAt < $1.fetchedAt }
            .prefix(max(0, alive.count - maxEntries))
            .forEach { remove($0.url) }
    }

    private func write(_ forecast: Forecast, to url: URL) {
        guard let data = try? JSONEncoder().encode(forecast) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    private func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
