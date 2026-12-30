// The number of the biggest window of the program at a path, for `screencapture -l`. Brings the program to the front, or
// the buttons of its window would be grey.
import AppKit

let path = CommandLine.arguments[1]
let programs = NSWorkspace.shared.runningApplications.filter { $0.executableURL?.path == path }
let mine = programs.map(\.processIdentifier)
programs.first?.activate(options: .activateAllWindows)
Thread.sleep(forTimeInterval: 1)
let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] ?? []
let sizes = windows.compactMap { window -> (number: Int, area: Double)? in
    guard let owner = window[kCGWindowOwnerPID as String] as? Int32, mine.contains(owner),
        let number = window[kCGWindowNumber as String] as? Int,
        let bounds = window[kCGWindowBounds as String] as? [String: Double]
    else { return nil }
    return (number, (bounds["Width"] ?? 0) * (bounds["Height"] ?? 0))
}
guard let biggest = sizes.max(by: { $0.area < $1.area }) else { exit(1) }
print(biggest.number)
