import Foundation

/// Counts the frogs in a picture of the screen. What the app says about itself does not tell what is drawn.
enum Frogs {
    /// Points between two spots looked at.
    private static let step = 2
    /// Steps. His hands lie a little beside his head, but belong to him.
    private static let reach = 12
    /// Fewer spots are not a frog.
    private static let least = 60

    static func count(in picture: Picture) -> Int {
        var left: Set<Spot> = []
        for y in 0..<Int(picture.size.height) / step {
            for x in 0..<Int(picture.size.width) / step {
                let colour = picture.colour(x: CGFloat(x * step), y: CGFloat(y * step))
                if isHis(colour) { left.insert(Spot(x: x, y: y)) }
            }
        }
        var count = 0
        while let first = left.popFirst() {
            var size = 0
            var open = [first]
            while let spot = open.popLast() {
                size += 1
                for x in spot.x - reach...spot.x + reach {
                    for y in spot.y - reach...spot.y + reach {
                        if let near = left.remove(Spot(x: x, y: y)) { open.append(near) }
                    }
                }
            }
            if size >= least { count += 1 }
        }
        return count
    }

    private struct Spot: Hashable {
        let x: Int
        let y: Int
    }

    /// The strong green of his skin, which no temperature and no map has.
    private static func isHis(_ colour: Picture.Colour) -> Bool {
        colour.red < 50 && colour.green > 110 && colour.blue < 80
    }
}
