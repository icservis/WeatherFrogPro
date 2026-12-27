import SwiftUI

extension View {
    /// Shows every mood of the frog instead of this view when a sample build is started with
    /// `-showFrogGallery YES`. With `-frogStrips 1` and `2` each movement as twelve pictures instead,
    /// and with `-frogStill YES` nothing moves.
    @ViewBuilder func frogGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showFrogGallery") {
            FrogGallery(strips: UserDefaults.standard.integer(forKey: "frogStrips"))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if SAMPLE_WEATHER
private struct FrogGallery: View {
    /// Which page of strips, 0 for the living frogs.
    let strips: Int

    @State private var sounds = FrogSounds()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                switch strips {
                case 1: FrogStrips()
                case 2: FrogWaitingStrips()
                default:
                    ForEach(FrogMood.allCases, id: \.self) { mood in
                        FrogOnEdge(mood: mood, sounds: sounds)
                    }
                    WaitingFrog()
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(Palette(.sun, isDark: colorScheme == .dark).paper))
        #if os(macOS)
        // Takes the picture when started with `-snapshot YES`.
        .modifier(AttentionObserver { _, _ in })
        #endif
    }
}

/// One mood on the edge of a sheet.
private struct FrogOnEdge: View {
    let mood: FrogMood
    let sounds: FrogSounds

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = Palette(mood == .sleepy ? .night : .sun, isDark: colorScheme == .dark)
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: mood.rawValue)
                .font(.headline)
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    SkyView(fields: palette.sky, ratio: 1)
                        .frame(height: 10 + FrogPicture.chin)
                    Color(palette.paper)
                }
                LivingFrog(mood: mood, sounds: sounds)
                    .padding(.top, 10)
            }
            .frame(width: 460, height: 150)
        }
    }
}

private struct FrogStrips: View {
    /// Any moments will do, but always the same ones.
    private static let start = 800_000_000.0

    var body: some View {
        strip("blink") { FrogTiming(mood: .awake, seed: 7, tap: Self.start).pose(at: Self.start - 0.02 + $0 * 0.02) }
        strip("slow blink") {
            FrogTiming(mood: .sleepy, seed: 7, tap: Self.start).pose(at: Self.start - 0.05 + $0 * 0.035)
        }
        strip("peek") { FrogTiming(mood: .asleep, seed: 7, tap: Self.start).pose(at: Self.start - 0.05 + $0 * 0.055) }
        strip("finger") { FrogPose(eyes: .open, finger: [0, 1, 2, 3, 4, 5, 5, 5, 4, 2, 0, 0][Int($0)]) }
    }

    @ViewBuilder private func strip(_ name: String, pose: @escaping (Double) -> FrogPose) -> some View {
        Text(verbatim: name)
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(230)), count: 4), spacing: 4) {
            ForEach(0..<12, id: \.self) { index in
                FrogPicture(pose: pose(Double(index)), size: CGSize(width: 212, height: 64))
            }
        }
    }
}

private struct FrogWaitingStrips: View {
    var body: some View {
        Text(verbatim: "drumming and a blink")
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(150)), count: 6)) {
            ForEach(0..<12, id: \.self) { index in
                WaitingFrogPicture(pose: waiting(index))
                    .aspectRatio(WaitingFrogPicture.size, contentMode: .fit)
            }
        }
    }

    private func waiting(_ index: Int) -> WaitingTiming.Pose {
        let round = (800_000_000.0 / WaitingTiming.round).rounded(.up) * WaitingTiming.round
        var pose = WaitingTiming(seed: 7).pose(at: round + Double(index) * 0.06)
        pose.eyes = [.open, .open, .half, .closed, .half, .open][index % 6]
        return pose
    }
}
#endif
