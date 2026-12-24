import Foundation

/// File cache of raw responses. One file per entry: a line of JSON metadata, then the body.
/// A missing or damaged file is a miss, and failing to write is ignored.
public actor ForecastStore {
    private static let fileExtension = "entry"

    private struct Header: Codable {
        let savedAt: Date
        let expires: Date
        let lastModified: String?
        let isStale: Bool
        let bodyLength: Int
    }

    private let directory: URL
    private let maxEntries: Int

    public init(directory: URL, maxEntries: Int = 64) {
        self.directory = directory
        self.maxEntries = max(1, maxEntries)
    }

    func response(for key: String) -> StoredResponse? {
        read(file(for: key))
    }

    func save(_ response: StoredResponse, for key: String) {
        let header = Header(
            savedAt: response.savedAt,
            expires: response.expires,
            lastModified: response.lastModified,
            isStale: response.isStale,
            bodyLength: response.body.count)
        guard var data = try? JSONEncoder().encode(header) else { return }
        data.append(UInt8(ascii: "\n"))
        data.append(response.body)

        let target = file(for: key)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: target, options: .atomic)
        } catch {
            return
        }
        trim(keeping: target)
    }

    private func file(for key: String) -> URL {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789._-+")
        let name = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? "invalid"
        return directory.appending(path: "\(name).\(Self.fileExtension)", directoryHint: .notDirectory)
    }

    private func read(_ url: URL) -> StoredResponse? {
        guard let data = try? Data(contentsOf: url),
              let newline = data.firstIndex(of: UInt8(ascii: "\n")),
              let header = try? JSONDecoder().decode(Header.self, from: data[..<newline])
        else { return nil }
        let body = Data(data[data.index(after: newline)...])
        guard body.count == header.bodyLength else { return nil }
        return StoredResponse(
            body: body,
            savedAt: header.savedAt,
            expires: header.expires,
            lastModified: header.lastModified,
            isStale: header.isStale)
    }

    /// Removes the oldest entries over the limit. Damaged files count as oldest.
    private func trim(keeping newest: URL) {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil)
        else { return }
        let entries = contents.filter { $0.pathExtension == Self.fileExtension }
        let excess = entries.count - maxEntries
        guard excess > 0 else { return }
        entries
            .filter { $0.lastPathComponent != newest.lastPathComponent }
            .map { (url: $0, savedAt: read($0)?.savedAt ?? .distantPast) }
            .sorted { $0.savedAt < $1.savedAt }
            .prefix(excess)
            .forEach { try? FileManager.default.removeItem(at: $0.url) }
    }
}
