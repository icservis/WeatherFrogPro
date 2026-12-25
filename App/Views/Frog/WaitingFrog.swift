import SwiftUI

/// The frog with the stopwatch while the weather loads: he drums his fingers and blinks.
struct WaitingFrog: View {
    var isResting = false

    @State private var seed = UInt64.random(in: .min ... .max)

    var body: some View {
        FrogTimeline(motion: WaitingTiming(seed: seed), isResting: isResting) { pose in
            WaitingFrogPicture(pose: pose)
        }
        .aspectRatio(WaitingFrogPicture.size, contentMode: .fit)
        .frame(maxWidth: 240, maxHeight: 300)
        .accessibilityElement()
        .accessibilityLabel(Text("Frog waiting"))
        .accessibilityAddTraits(.isImage)
    }
}

/// One pose of the waiting frog. All layers have the size of the whole picture, and with the fingers down they
/// give the still one again, so that nothing jumps when he begins and stops.
struct WaitingFrogPicture: View {
    let pose: WaitingTiming.Pose

    static let size = CGSize(width: 237, height: 326.5)

    var body: some View {
        ZStack {
            if pose.isDrumming {
                layer(.frogWaitingBase)
                ForEach(Finger.all) { finger in
                    layer(finger.image)
                        .rotationEffect(.radians(finger.turn * pose.fingers[finger.id]), anchor: finger.knuckle)
                }
            } else {
                layer(.waitingFrog)
            }
            switch pose.eyes {
            case .open: EmptyView()
            case .half: layer(.frogWaitingLidsHalf)
            case .closed: layer(.frogWaitingLidsClosed)
            }
        }
    }

    private func layer(_ image: ImageResource) -> some View {
        Image(image)
            .resizable()
            .interpolation(.high)
    }

    private struct Finger: Identifiable {
        let id: Int
        let image: ImageResource
        /// The point it turns about.
        let knuckle: UnitPoint
        /// At its highest, in radians.
        let turn: Double

        /// Knuckles in the pixels of the picture, 474 x 653.
        static let all = [
            Finger(id: 0, image: .frogWaitingFinger1, knuckle: at(279.8, 190.7), turn: 0.13),
            Finger(id: 1, image: .frogWaitingFinger2, knuckle: at(278.2, 198.9), turn: 0.155),
            Finger(id: 2, image: .frogWaitingFinger3, knuckle: at(293, 208.8), turn: 0.17),
            Finger(id: 3, image: .frogWaitingFinger4, knuckle: at(311.2, 217.9), turn: 0.2),
        ]

        private static func at(_ x: Double, _ y: Double) -> UnitPoint {
            UnitPoint(x: x / 474, y: y / 653)
        }
    }
}
