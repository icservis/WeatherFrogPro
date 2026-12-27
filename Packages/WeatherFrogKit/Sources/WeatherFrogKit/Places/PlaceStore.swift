import Foundation

/// Keeps the place book in a file, which widgets will read too.
public actor PlaceStore {
    /// Raise when the format changes in a way that an older app cannot read.
    private static let version = 1

    private struct Header: Codable {
        let version: Int
    }

    private struct Contents: Codable {
        let version: Int
        let book: PlaceBook
    }

    private let file: URL
    /// The last load could not open the file, so whoever holds the empty book has not seen what is in it.
    private var missedLoad = false

    public init(file: URL) {
        self.file = file
    }

    /// The last `load` could not open the file, so what is in it has not been seen.
    public var hasUnreadFile: Bool { missedLoad }

    /// The saved book for a process that only looks, as a widget does. It never renames, repairs or writes
    /// anything. Empty without a file, `nil` when there is one that cannot be opened or understood.
    public static func peek(at file: URL) -> PlaceBook? {
        do {
            return decoded(try Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            return PlaceBook()
        } catch {
            return nil
        }
    }

    /// `nil` for a damaged file, or one from a newer app.
    private static func decoded(_ data: Data) -> PlaceBook? {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data), header.version == version else { return nil }
        return try? decoder.decode(Contents.self, from: data).book
    }

    /// The saved book, or an empty one when there is none that can be read.
    public func load() -> PlaceBook {
        do {
            let book = try read()
            missedLoad = false
            return book ?? PlaceBook()
        } catch {
            missedLoad = true
            return PlaceBook()
        }
    }

    /// Never writes over a file that could not be read: it throws instead, until a `load` has opened it.
    public func save(_ book: PlaceBook) throws {
        guard !missedLoad else { throw CocoaError(.fileReadUnknown) }
        // Sets a damaged file aside first, even when nothing was loaded before.
        _ = try read()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(Contents(version: Self.version, book: book))
        try data.write(to: file, options: .atomic)
    }

    /// `nil` when there is no file. A damaged file, or one from a newer app, is renamed and counts as none.
    /// Throws when the file is there but cannot be opened, as on a locked device, or cannot be renamed.
    private func read() throws -> PlaceBook? {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }

        if let book = Self.decoded(data) { return book }
        try setAside()
        return nil
    }

    /// Where a file goes that is damaged, or from a newer app.
    static func aside(_ file: URL) -> URL {
        file.deletingLastPathComponent()
            .appending(path: file.lastPathComponent + ".damaged", directoryHint: .notDirectory)
    }

    private func setAside() throws {
        let aside = Self.aside(file)
        try? FileManager.default.removeItem(at: aside)
        try FileManager.default.moveItem(at: file, to: aside)
    }
}
