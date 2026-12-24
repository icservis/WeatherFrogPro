#if DEBUG && os(macOS)
import AppKit

/// For looking at the Mac window where the screen cannot be captured, as when it is locked:
/// `-snapshot YES [-snapshotSize 1200x800] [-snapshotAfter 4]`. The app draws its own window,
/// prints it as base64 and quits. While it runs the window counts as in front, or a locked
/// screen would make it hidden and nothing would be asked for.
///
/// Not in such a picture: the sidebar's material and often its list (printed on its own line),
/// the look of a selected row, toolbar glass, menus, and anything in another window.
@MainActor
enum WindowSnapshot {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "snapshot") }

    private static var isTaken = false

    static func take(_ window: NSWindow) {
        guard !isTaken else { return }
        isTaken = true
        // So that the size asked for here is not remembered as the person's.
        window.setFrameAutosaveName("")
        let arguments = UserDefaults.standard
        let size = arguments.string(forKey: "snapshotSize")?.split(separator: "x").compactMap { Double($0) }
        if let size, size.count == 2 {
            window.setContentSize(NSSize(width: size[0], height: size[1]))
        }
        let wait = arguments.double(forKey: "snapshotAfter")
        Task {
            try? await Task.sleep(for: .seconds(wait > 0 ? wait : 4))
            // The content view's parent, which has the title bar too.
            if let content = window.contentView, let frame = content.superview {
                write(frame, as: "SNAPSHOT")
                if let list = firstTable(in: content) {
                    write(list, as: "LIST")
                }
            }
            fflush(stdout)
            NSApp.terminate(nil)
        }
    }

    private static func write(_ view: NSView, as label: String) {
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        guard let png = image.representation(using: .png, properties: [:]) else { return }
        print("\(label) \(png.base64EncodedString())")
    }

    private static func firstTable(in view: NSView) -> NSTableView? {
        view as? NSTableView ?? view.subviews.lazy.compactMap(firstTable).first
    }
}
#endif
