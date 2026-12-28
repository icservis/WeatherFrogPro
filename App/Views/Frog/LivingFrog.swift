import SwiftUI

/// The frog who holds the edge of the sheet: he blinks, breathes and sometimes lifts a finger.
/// Takes the place of the still picture, with the same frame and the chin at the same height.
struct LivingFrog: View {
    let mood: FrogMood
    var isResting = false
    var size = FrogPicture.size
    /// With sounds he can be tapped, and answers with a blink and a croak, as far as the settings allow.
    var sounds: FrogSounds?

    @State private var seed = UInt64.random(in: .min ... .max)
    @State private var tap: TimeInterval?
    @AppStorage(FrogSounds.key) private var isSoundOn = FrogSounds.isOnAtFirst
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let sounds, let answer {
            Button {
                tap = Date.now.timeIntervalSinceReferenceDate
                sounds.play(.croak)
            } label: {
                frog.contentShape(FrogBody())
            }
            .buttonStyle(UnchangedButtonStyle())
            .accessibilityLabel(Text("Frog", comment: "VoiceOver: the frog on the weather screen, who can be tapped."))
            .accessibilityHint(hint(answer))
        } else {
            frog
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var answer: FrogAnswer? {
        FrogAnswer(isMoving: !(isResting || reduceMotion || FrogStill.isOn), isSoundOn: isSoundOn)
    }

    private func hint(_ answer: FrogAnswer) -> Text {
        switch answer {
        case .blinkAndCroak:
            Text("Blinks and croaks.", comment: "VoiceOver hint: what the frog does when he is tapped.")
        case .blink:
            Text("Blinks.", comment: "VoiceOver hint: what the frog does when he is tapped and his sounds are off.")
        case .croak:
            Text("Croaks.", comment: "VoiceOver hint: what the frog does when he is tapped and nothing may move.")
        }
    }

    private var frog: some View {
        FrogTimeline(motion: FrogTiming(mood: mood, seed: seed, tap: tap), isResting: isResting) { pose in
            FrogPicture(pose: pose, size: size)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// One pose of the frog on the edge. Every picture has the same size and the same chin line.
struct FrogPicture: View {
    let pose: FrogPose
    var size = Self.size

    static let size = CGSize(width: 424, height: 128)
    /// From the top of the picture down to the line that lies on the edge.
    static let chin = 93.5
    /// In points, however large he is.
    private static let deepestBreath = 0.5

    var body: some View {
        let chin = Self.chin / Self.size.height
        Image(picture)
            .resizable()
            .interpolation(.high)
            // He may blink while the page is on its way to another. One picture fading into the next, he would be
            // seen through.
            .contentTransition(.identity)
            .frame(width: size.width, height: size.height)
            .scaleEffect(
                x: 1, y: 1 + Self.deepestBreath * pose.breath / (chin * size.height),
                anchor: UnitPoint(x: 0.5, y: chin))
    }

    private var picture: ImageResource {
        switch pose.eyes {
        case .closed: .frogEdgeClosed
        case .half: .frogEdgeHalf
        case .open: pose.finger == 0 ? .frogEdgeOpen : Self.fingers[pose.finger - 1]
        }
    }

    private static let fingers: [ImageResource] = [
        .frogEdgeFinger1, .frogEdgeFinger2, .frogEdgeFinger3, .frogEdgeFinger4, .frogEdgeFinger5,
    ]
}

/// The frog himself is the answer to a tap, so nothing else changes.
private struct UnchangedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}
