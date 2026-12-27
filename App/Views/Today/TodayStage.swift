import CoreGraphics

extension Stage {
    /// Where the system writes the time and its signs: beside the camera, or right across older screens. With room
    /// beside the page they stand there, under the camera.
    /// - Parameter sides: from left to right.
    func systemSigns(beside sides: PageSides) -> [CGRect] {
        guard sides.isEmpty else {
            return [(-sides.leading, sides.leading), (size.width, sides.trailing)].filter { $0.1 > 0 }.map { x, width in
                CGRect(x: x, y: 84, width: width, height: 70)
            }
        }
        guard safeTop > 40 else { return [CGRect(x: 0, y: 0, width: size.width, height: safeTop)] }
        return [(0.12, 0.15), (0.71, 0.23)].map { start, share in
            CGRect(x: start * size.width, y: safeTop / 2 - 11, width: share * size.width, height: 26)
        }
    }

    /// Down to here nothing covers the rows: below are the buttons, and in a sample build its sign over them.
    var freeFoot: CGFloat {
        #if SAMPLE_WEATHER
        size.height - 126
        #else
        size.height - 89
        #endif
    }

    /// How far the page is scrolled to show something on it whole, or from its beginning when it is too
    /// long for that. The rim is pinned then, where the page may rest.
    func offset(showing frame: CGRect) -> CGFloat {
        max(travel, min(frame.maxY - freeFoot, frame.minY - pin - 34))
    }

    /// The same for something that has just grown, or `nil` when it can be seen as the page stands.
    func offset(revealing frame: CGRect, scrolled: CGFloat) -> CGFloat? {
        guard frame.maxY - scrolled > freeFoot else { return nil }
        let offset = offset(showing: frame)
        return offset > scrolled ? offset : nil
    }
}
