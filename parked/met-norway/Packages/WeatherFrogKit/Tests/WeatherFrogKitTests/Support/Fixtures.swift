import Foundation

/// The repository's saved MET responses.
enum Fixtures {
    static let folder: URL = {
        var url = URL(filePath: #filePath)
        // Support, WeatherFrogKitTests, Tests, WeatherFrogKit, Packages (and this file).
        for _ in 0..<6 { url.deleteLastPathComponent() }
        return url.appending(path: "Fixtures", directoryHint: .isDirectory)
    }()

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: folder.appending(path: name))
    }
}
