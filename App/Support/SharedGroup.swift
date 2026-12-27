import Foundation
import WeatherFrogKit

/// What app and widgets share, through the app group that SHARED_GROUP in project.yml names. All of it is `nil`
/// in a build without one. The system is not asked then, as on a Mac it would put a question to the person.
enum SharedGroup {
    private static let id = (Bundle.main.object(forInfoDictionaryKey: "SharedGroup") as? String)
        .flatMap { $0.isEmpty ? nil : $0 }

    /// On iOS also `nil` when the build is not signed for its group. A Mac gives a folder all the same, so a Mac build
    /// without the group in its entitlements must not name one.
    static let folder = id.flatMap(FileManager.default.containerURL).map(SharedFolder.init)

    /// Holds the chosen units and nothing else. Safe from every thread, as Apple documents for `UserDefaults`,
    /// although the type is not marked so.
    nonisolated(unsafe) static let defaults = folder == nil ? nil : id.flatMap(UserDefaults.init(suiteName:))
}
