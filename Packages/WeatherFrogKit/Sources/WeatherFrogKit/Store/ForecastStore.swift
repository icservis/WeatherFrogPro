import Foundation

/// Keeps the last forecast of each place on disk, only until its parts expire. A store for widgets keeps hours and days
/// for longer, see `WidgetTimeline.carry`, and gives them only to who asks for the last forecast.
///
/// App and widgets may use one folder at the same time. Atomic writes are enough for that: a reader finds the old
/// file or the new one, never half of one. Wiping looks again right before it writes or deletes, so that it hardly ever
/// undoes what the other has just saved. Should it, the older forecast is used while it is valid, or one more is asked
/// for.
///
/// A file's date of modification says when its place was last asked for, by either of them. Over the limit, the place
/// goes first that nobody has asked for longest.
public actor ForecastStore {
    /// Only files with this ending are ever read or deleted.
    private static let suffix = ".forecast.json"

    private let directory: URL
    private let maxEntries: Int
    /// How long after their fetch hours and days stay, even when they have expired.
    private let keep: TimeInterval
    /// Until it has been looked through.
    private var former: URL?

    /// - Parameters:
    ///   - former: the folder used before this one. What is still valid there is copied at the first use.
    ///   - keep: how long after their fetch hours and days stay on the disk, even when they have expired. All who use
    ///     one folder have to say the same, or one wipes what the other keeps.
    public init(directory: URL, former: URL? = nil, maxEntries: Int = 64, keep: TimeInterval = 0) {
        self.directory = directory
        self.former = former
        self.maxEntries = max(1, maxEntries)
        self.keep = keep
    }

    /// The unexpired parts for a place, whatever else is kept. A missing or damaged file is a miss.
    /// - Parameter noting: whether the file remembers that somebody asked.
    func forecast(for place: Coordinate, at date: Date, noting: Bool = true) -> Forecast? {
        lastForecast(for: place, at: date, noting: noting)?.unexpired(at: date)
    }

    /// The same with the hours and days that are kept after their expiry. Each part says itself when it has expired.
    func lastForecast(for place: Coordinate, at date: Date, noting: Bool = true) -> Forecast? {
        takeOver(at: date)
        let file = file(for: place)
        guard let rest = prune(file, at: date, keep: keep) else { return nil }
        if noting { note(date, on: file) }
        return rest
    }

    /// The newest that is kept with hours in one of the cells around that of a place. One that a clock ahead of time
    /// has dated in the future would be the newest for as long.
    func lastForecast(around place: Coordinate, at date: Date) -> Forecast? {
        // Nobody asks for these places, so none of them is noted.
        let near = place.neighbours.compactMap { prune(file(for: $0), at: date, keep: keep) }
        return Forecast.newestWithHours(of: near.filter { $0.fetchedAt <= date })
    }

    /// Failing to write is ignored: the store only saves calls, the app works without it.
    func save(_ forecast: Forecast, at date: Date) {
        takeOver(at: date)
        if let rest = forecast.unexpired(at: date) {
            write(rest, to: file(for: forecast.place), askedFor: date)
        }
        tidy(at: date)
    }

    /// Copies what is newer in the former folder. What has expired is wiped there too, as nobody else would do it, and
    /// kept no longer, as nobody reads it there.
    private func takeOver(at date: Date) {
        guard let old = former else { return }
        former = nil
        for url in files(in: old) {
            guard let rest = prune(url, at: date, keep: 0) else { continue }
            let target = file(for: rest.place)
            if let held = prune(target, at: date, keep: keep), held.fetchedAt >= rest.fetchedAt { continue }
            write(rest, to: target, askedFor: lastAsk(for: url))
        }
    }

    private func files(in folder: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasSuffix(Self.suffix) }
    }

    /// Whole hundredths of a degree, so the name never depends on the locale's decimal mark.
    private func file(for place: Coordinate) -> URL {
        let latitude = Int((place.latitude * 100).rounded())
        let longitude = Int((place.longitude * 100).rounded())
        return directory.appending(path: "\(latitude)_\(longitude)\(Self.suffix)", directoryHint: .notDirectory)
    }

    /// Reads a file and wipes what has expired from the disk too: Apple allows only short storage. Hours and days stay
    /// for as long as `keep` says. A file with nothing left, or a damaged one, is deleted.
    private func prune(_ url: URL, at date: Date, keep: TimeInterval) -> Forecast? {
        // A file that cannot be opened now, as on a locked device, is left alone.
        guard let data = try? Data(contentsOf: url) else { return nil }
        let stored = try? JSONDecoder().decode(Forecast.self, from: data)
        let rest = stored?.kept(for: keep, at: date)
        if let rest, rest == stored { return rest }
        let wiped = rest.flatMap { try? JSONEncoder().encode($0) }
        let asked = lastAsk(for: url)
        // All that took a while, and the other process may have saved a newer one since.
        guard (try? Data(contentsOf: url)) == data else {
            return prune(url, at: date, keep: keep)
        }
        if let wiped { write(wiped, to: url, askedFor: asked) } else { remove(url) }
        return rest
    }

    /// Prunes every file, then deletes those over the limit that nobody has asked for longest.
    private func tidy(at date: Date) {
        let alive = files(in: directory)
            .filter { prune($0, at: date, keep: keep) != nil }
            .map { (url: $0, asked: lastAsk(for: $0)) }
        alive
            .sorted { $0.asked < $1.asked }
            .prefix(max(0, alive.count - maxEntries))
            .forEach { remove($0.url) }
    }

    private func lastAsk(for url: URL) -> Date {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.modificationDate] as? Date ?? .distantPast
    }

    private func note(_ asked: Date, on url: URL) {
        try? FileManager.default.setAttributes([.modificationDate: asked], ofItemAtPath: url.path)
    }

    private func write(_ forecast: Forecast, to url: URL, askedFor asked: Date) {
        guard let data = try? JSONEncoder().encode(forecast) else { return }
        write(data, to: url, askedFor: asked)
    }

    private func write(_ data: Data, to url: URL, askedFor asked: Date) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        note(asked, on: url)
    }

    private func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
