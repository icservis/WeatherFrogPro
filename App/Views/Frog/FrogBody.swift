import SwiftUI

/// Where he can be tapped: his head and his hands. The sheet between them and the empty corners of the picture
/// belong to what lies there.
struct FrogBody: Shape {
    func path(in rect: CGRect) -> Path {
        func part(_ x: ClosedRange<Double>, _ y: ClosedRange<Double>) -> CGRect {
            CGRect(
                x: rect.minX + x.lowerBound * rect.width, y: rect.minY + y.lowerBound * rect.height,
                width: (x.upperBound - x.lowerBound) * rect.width, height: (y.upperBound - y.lowerBound) * rect.height)
        }
        var path = Path()
        // Eyes and head, down to the chin.
        path.addEllipse(in: part(0.24...0.45, 0.02...0.6))
        path.addEllipse(in: part(0.535...0.74, 0.02...0.6))
        path.addRect(part(0.25...0.74, 0.29...0.75))
        // Each hand, and the fingers that hang over the edge.
        path.addRect(part(0.075...0.27, 0.6...0.78))
        path.addRect(part(0.725...0.92, 0.6...0.78))
        path.addRect(part(0.02...0.205, 0.77...0.98))
        path.addRect(part(0.785...0.975, 0.77...0.98))
        return path
    }
}

/// What he does when he is tapped.
enum FrogAnswer: Hashable, Sendable {
    case blink, croak, blinkAndCroak

    /// Nothing if he can do neither, and then he cannot be tapped.
    init?(isMoving: Bool, isSoundOn: Bool) {
        switch (isMoving, isSoundOn) {
        case (true, true): self = .blinkAndCroak
        case (true, false): self = .blink
        case (false, true): self = .croak
        case (false, false): return nil
        }
    }
}
