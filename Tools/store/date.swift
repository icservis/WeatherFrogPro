// Writes the date in the status bar of an iPad's picture anew: date.swift <in.png> <out.png> <text> <clock>
// `simctl status_bar` writes a Czech date as "Fri 14 4". The clock tells where the date begins.
import AppKit

let words = CommandLine.arguments
guard words.count == 5, let bitmap = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: words[1]))) else {
    exit(1)
}
let (wide, high) = (bitmap.pixelsWide, bitmap.pixelsHigh)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let page = CGContext(
    data: nil, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: wide * 4, space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
page.draw(bitmap.cgImage!, in: CGRect(x: 0, y: 0, width: wide, height: high))
// The font, its size and its places are measured on a real Czech status bar, where the space before the month is narrow.
let font = NSFont.systemFont(ofSize: 14, weight: .medium)
func line(_ text: String, _ ink: NSColor = .black) -> CTLine {
    CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: ink]))
}
func width(_ text: String) -> Double { 2 * CTLineGetTypographicBounds(line(text), nil, nil, nil) }
let start = Int((50 + width(words[4]) + 20).rounded())
let month = words[3].lastIndex(of: " ")!

// The sky goes on under the old date, blended from what lies around it on all four sides.
let bytes = page.data!.assumingMemoryBound(to: UInt8.self)
let (left, right, top, bottom) = (start - 6, start + 156, 11, 54)
var light = 0
for part in 0..<3 {
    func at(_ x: Int, _ y: Int) -> Double { Double(bytes[(y * wide + x) * 4 + part]) }
    for y in top + 1..<bottom {
        light += Int(at(left, y))
        let down = Double(y - top) / Double(bottom - top)
        for x in left + 1..<right {
            let along = Double(x - left) / Double(right - left)
            let across = at(left, y) * (1 - along) + at(right, y) * along
            let upright = at(x, top) * (1 - down) + at(x, bottom) * down
            let corners = (at(left, top) * (1 - along) + at(right, top) * along) * (1 - down)
                + (at(left, bottom) * (1 - along) + at(right, bottom) * along) * down
            bytes[(y * wide + x) * 4 + part] = UInt8(min(max(across + upright - corners, 0), 255).rounded())
        }
    }
}
let ink = light / (42 * 3) > 128 ? NSColor.black : .white
page.setAllowsFontSmoothing(false)
page.scaleBy(x: 2, y: 2)
var place = Double(start)
for (part, space) in [(String(words[3][..<month]), 3.7), (String(words[3][month...].dropFirst()), 0.0)] {
    page.textPosition = CGPoint(x: place / 2, y: Double(high - 42) / 2)
    CTLineDraw(line(part, ink), page)
    place = (place + width(part) + space).rounded()
}
let done = NSBitmapImageRep(cgImage: page.makeImage()!)
try done.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: words[2]))
