import AVFoundation

/// The frog's quiet sounds. Nothing sounds by itself: call this only for something the person did.
@MainActor
final class FrogSounds {
    enum Sound: String {
        /// A tap on the frog.
        case croak
        /// The weather was pulled down to load it again.
        case drip
        /// A small step, such as from one hour to the next.
        case tick
    }

    /// The switch in the settings: `@AppStorage(FrogSounds.key) var isOn = FrogSounds.isOnAtFirst`.
    nonisolated static let key = "frogSounds"
    /// A Mac has no silent switch, so there he is asked to croak first.
    nonisolated static let isOnAtFirst: Bool = {
        #if os(macOS)
        false
        #else
        true
        #endif
    }()

    private let settings: UserDefaults
    private var players: [Sound: AVAudioPlayer] = [:]

    init(settings: UserDefaults = .standard) {
        self.settings = settings
    }

    var isOn: Bool {
        settings.object(forKey: Self.key) == nil ? Self.isOnAtFirst : settings.bool(forKey: Self.key)
    }

    func play(_ sound: Sound) {
        guard isOn, let player = player(for: sound) else { return }
        #if os(iOS)
        // Silent with the silent switch, and music goes on.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        player.currentTime = 0
        player.play()
    }

    private func player(for sound: Sound) -> AVAudioPlayer? {
        if let player = players[sound] { return player }
        guard let file = Bundle.main.url(forResource: sound.rawValue, withExtension: "caf") else { return nil }
        let player = try? AVAudioPlayer(contentsOf: file)
        players[sound] = player
        return player
    }
}
