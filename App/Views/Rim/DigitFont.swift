import SwiftUI
import Synchronization

/// The system's font with digits of one width, for texts that are measured before they are drawn. Making a font costs
/// far more than measuring a word with it, and all threads wait for each other meanwhile, so each is made once.
enum DigitFont {
    #if os(macOS)
    typealias Platform = NSFont
    #else
    typealias Platform = UIFont
    #endif

    private struct Style: Hashable {
        var size: CGFloat
        var weight: Platform.Weight
    }

    private static let made = Mutex<[Style: Platform]>([:])

    static func of(size: CGFloat, weight: Platform.Weight) -> Platform {
        let style = Style(size: size, weight: weight)
        return made.withLock { made in
            if let font = made[style] { return font }
            let font = Platform.monospacedDigitSystemFont(ofSize: size, weight: weight)
            made[style] = font
            return font
        }
    }
}
