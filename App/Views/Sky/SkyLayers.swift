import QuartzCore
import SwiftUI

/// Pictures that drift across the sky. The system moves them by one long animation that begins again and again, so
/// the app sleeps meanwhile.
///
/// They stand still, where they are, while the page is covered or the app is not in front, and in Low Power Mode,
/// and go on from there. With Reduce Motion they stand as at the moment 0, which is the picture a look composes.
struct SkyLayers: View {
    let drifts: [SkyDrift]
    var isCovered = false
    /// Where words stand: there the layers fade to `calm`, from 1, as they are, to 0, gone.
    var quiet: [CGRect] = []
    var calm = 1.0
    /// Over how many points beside the words they come back.
    var reach: CGFloat = 18
    /// Where nothing of the layers is left. It ends softly, so far away.
    var gone: [CGRect] = []

    @State private var isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        SkyLayersHost(
            order: SkyMotor.Order(
                drifts: drifts, rest: rest, quiet: calm < 1 ? quiet : [], calm: calm, reach: reach, gone: gone))
            .onReceive(
                NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
                    .receive(on: RunLoop.main)
            ) { _ in isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var rest: SkyMotor.Rest {
        if reduceMotion { return .composed }
        return isCovered || scenePhase != .active || isSavingPower ? .held : .moving
    }
}

/// The layers behind `SkyLayers`, the same on every system.
@MainActor
final class SkyMotor {
    enum Rest: Hashable {
        /// On their way, held where they are, or as at the moment 0.
        case moving, held, composed
    }

    struct Order: Hashable {
        var drifts: [SkyDrift]
        var rest: Rest
        var quiet: [CGRect]
        var calm: Double
        var reach: CGFloat = 18
        var gone: [CGRect] = []

        fileprivate var veil: SkyCalm { SkyCalm(quiet: quiet, calm: calm, reach: reach, gone: gone) }
    }

    let root = CALayer()

    private var order: Order?
    private var size = CGSize.zero
    private var trains: [String: Train] = [:]
    /// The seconds travelled until the last halt, and when it went on from there.
    private var travelled: TimeInterval = SkyMotor.firstMoment
    private var departed: TimeInterval?
    /// When it was shown first.
    private var born: TimeInterval?
    private let course: SkyCourse

    /// How long a layer takes to come and to go.
    nonisolated static let fade: TimeInterval = 0.6
    /// What is painted only now comes sooner to a new page, or it would stand there without its sun.
    private static let firstFade: TimeInterval = 0.25
    /// So long a page takes to find its measures. Until then nothing fades from one place to another.
    private static let settling: TimeInterval = 1

    /// `-skyAt 40` begins so many seconds later, for pictures of other moments.
    fileprivate static let firstMoment: TimeInterval = {
        #if DEBUG
        UserDefaults.standard.double(forKey: "skyAt")
        #else
        0
        #endif
    }()

    private let now: () -> TimeInterval

    /// - Parameters:
    ///   - course: where the sky before has come to, from which this one goes on.
    ///   - now: the clock by which the system's animations go.
    init(course: SkyCourse = .shared, now: @escaping () -> TimeInterval = CACurrentMediaTime) {
        self.course = course
        self.now = now
        root.masksToBounds = true
        root.anchorPoint = .zero
    }

    private var isSettling: Bool { born.map { now() - $0 < Self.settling } ?? true }

    private var moment: TimeInterval { travelled + (departed.map { now() - $0 } ?? 0) }

    func show(_ new: Order, in newSize: CGSize) {
        guard newSize.width > 0, newSize.height > 0, new != order || newSize != size else { return }
        let old = order, isResized = newSize != size
        order = new
        size = newSize
        born = born ?? now()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.bounds.size = newSize
        root.position = .zero
        if isResized || old?.veil != new.veil { veil(new.veil, isResized: isResized) }
        turn(to: new.rest, from: old?.rest)
        lay(new.drifts, isResized: isResized)
        CATransaction.commit()
    }

    private func turn(to rest: Rest, from old: Rest?) {
        guard rest != old else { return }
        travelled = old == nil ? course.moment(at: now()) : moment
        departed = rest == .moving ? now() : nil
        if rest == .composed {
            travelled = Self.firstMoment
            // It would jump there.
            if old != nil { fadeOver(root) }
        }
        // One that never moved says nothing of where the others are.
        if rest == .moving || old == .moving { course.note(travelled, departed: departed) }
        for train in trains.values { train.run(from: travelled, departed: departed) }
    }

    private func lay(_ drifts: [SkyDrift], isResized: Bool) {
        var left = trains
        for (place, drift) in drifts.enumerated() {
            if let train = left[drift.id], train.drift.isSameWay(as: drift) {
                left[drift.id] = nil
                train.top.zPosition = CGFloat(place)
                if isResized { train.fill(size) }
                if train.drift != drift { change(train, to: drift) }
                continue
            }
            // A page that finds its measures and a sky of another size take their new places at once, as the page
            // does. To fade over with every point that a window grows would leave nothing standing.
            if isSettling || isResized, let train = left[drift.id], train.drift.picture == drift.picture {
                left[drift.id] = nil
                train.top.zPosition = CGFloat(place)
                train.stand(as: drift, in: size)
                train.run(from: travelled, departed: departed)
                continue
            }
            let train = Train(drift, size: size)
            train.top.zPosition = CGFloat(place)
            // Kept in the list of those that go until the new one stands in its place.
            root.addSublayer(train.top)
            train.run(from: travelled, departed: departed)
            trains[drift.id] = train
            load(train, isAtOnce: isSettling)
        }
        for (id, train) in left {
            if trains[id] === train { trains[id] = nil }
            train.leave(after: Self.fade)
        }
    }

    private func change(_ train: Train, to drift: SkyDrift) {
        let isRepainted = train.drift.picture != drift.picture
        let isAlreadyThere = train.isLoaded
        train.drift = drift
        if isRepainted {
            load(train)
        } else if isAlreadyThere {
            fadeOver(train.top)
            train.top.opacity = Float(drift.opacity)
        }
        train.run(from: travelled, departed: departed)
    }

    /// - Parameter isAtOnce: a new page has its sky from the beginning, if that is painted already.
    private func load(_ train: Train, isAtOnce: Bool = false) {
        let picture = train.drift.picture
        if let image = SkyStock.shared.ready(picture) { return train.show(image, fade: isAtOnce ? 0 : Self.fade) }
        Task { [weak train, fade = isAtOnce ? Self.firstFade : Self.fade] in
            guard let image = await SkyStock.shared.image(picture), let train, train.drift.picture == picture
            else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            train.show(image, fade: fade)
            CATransaction.commit()
        }
    }

    private func fadeOver(_ layer: CALayer) {
        let fade = CATransition()
        fade.type = .fade
        fade.duration = Self.fade
        layer.add(fade, forKey: "fadeOver")
    }

    private func veil(_ calm: SkyCalm, isResized: Bool) {
        guard let image = calm.mask(size) else { return root.mask = nil }
        let frame = CGRect(origin: .zero, size: SkyCalm.size(of: image))
        if !isResized, !isSettling, let mask = root.mask, let old = mask.contents {
            // Words move over the sky with the page, and take their calm with them.
            let fade = CABasicAnimation(keyPath: "contents")
            fade.fromValue = old
            fade.duration = 0.38
            mask.contents = image
            mask.add(fade, forKey: "fade")
            return
        }
        let mask = CALayer()
        mask.contents = image
        mask.frame = frame
        root.mask = mask
    }
}

/// How far the skies have come. A page that takes the place of another goes on from there, so that no cloud jumps
/// back when a page comes, and the one that still stands under it shows the same moment.
@MainActor
final class SkyCourse {
    static let shared = SkyCourse()

    private var travelled = SkyMotor.firstMoment
    private var departed: TimeInterval?

    func moment(at now: TimeInterval) -> TimeInterval { travelled + (departed.map { now - $0 } ?? 0) }

    fileprivate func note(_ travelled: TimeInterval, departed: TimeInterval?) {
        (self.travelled, self.departed) = (travelled, departed)
    }
}

/// How layers fade near words: from `calm` up to 3 pt beside them to 1 where `reach` ends.
struct SkyCalm: Sendable, Hashable {
    let quiet: [CGRect]
    let calm: Double
    let reach: CGFloat
    /// Where nothing is left at all.
    var gone: [CGRect] = []

    /// Points for a pixel. Coarse, because it is soft.
    private static let step: CGFloat = 3

    /// In points. It reaches a little over the sky it was made for.
    static func size(of mask: CGImage) -> CGSize {
        CGSize(width: CGFloat(mask.width) * step, height: CGFloat(mask.height) * step)
    }

    /// Alpha alone, `nil` where nothing fades.
    func mask(_ size: CGSize) -> CGImage? {
        guard !quiet.isEmpty && calm < 1 || !gone.isEmpty else { return nil }
        let step = Self.step
        let pixels = CGSize(width: (size.width / step).rounded(.up), height: (size.height / step).rounded(.up))
        guard let canvas = SkyStock.canvas(pixels), let data = canvas.data else { return nil }
        let bytes = data.bindMemory(to: UInt8.self, capacity: canvas.bytesPerRow * canvas.height)
        // Only the alpha counts, the fourth byte of each.
        memset_pattern4(data, [0, 0, 0, 255] as [UInt8], canvas.bytesPerRow * canvas.height)
        let places = (calm < 1 ? quiet.map { ($0, calm) } : []) + gone.map { ($0, 0) }
        for (words, calm) in places {
            // Only as far as it reaches: a wide window has many words and a mask of a hundred thousand points.
            let near = words.insetBy(dx: -reach - 3 - step, dy: -reach - 3 - step)
            let first = (column: max(0, Int(near.minX / step)), row: max(0, Int(near.minY / step)))
            let end = (
                column: min(canvas.width, Int(near.maxX / step) + 1),
                row: min(canvas.height, Int(near.maxY / step) + 1))
            for row in stride(from: first.row, to: end.row, by: 1) {
                for column in stride(from: first.column, to: end.column, by: 1) {
                    let x = (CGFloat(column) + 0.5) * step, y = (CGFloat(row) + 0.5) * step
                    let distance = hypot(max(words.minX - x, 0, x - words.maxX), max(words.minY - y, 0, y - words.maxY))
                    let loudness = min(1, max(0, (distance - 3) / reach))
                    let place = row * canvas.bytesPerRow + column * 4 + 3
                    bytes[place] = min(bytes[place], UInt8((255 * (calm + (1 - calm) * loudness)).rounded()))
                }
            }
        }
        return canvas.makeImage()
    }
}

extension SkyDrift {
    /// Whether one can become the other where it is, without a jump.
    fileprivate func isSameWay(as other: SkyDrift) -> Bool {
        var other = other
        other.picture = picture
        other.opacity = opacity
        return other == self
    }
}

/// All the layers of one drift: `top` comes and goes, `light` flashes, `cart` moves with the pictures on it.
@MainActor
private final class Train {
    var drift: SkyDrift
    let top = CALayer()
    private(set) var isLoaded = false

    private let light = CALayer()
    private let cart = CALayer()
    private var image: CGImage?

    init(_ drift: SkyDrift, size: CGSize) {
        self.drift = drift
        for layer in [top, light, cart] { layer.anchorPoint = .zero }
        top.opacity = 0
        top.addSublayer(light)
        light.addSublayer(cart)
        fill(size)
    }

    func fill(_ size: CGSize) {
        for layer in [top, light, cart] { layer.bounds.size = size }
        cart.sublayers = drift.corners(in: size).map { corner in
            let layer = CALayer()
            layer.frame = CGRect(origin: corner, size: drift.frame.size)
            if drift.isMirrored { layer.transform = CATransform3DMakeScale(-1, 1, 1) }
            layer.contents = image
            return layer
        }
    }

    /// Stands elsewhere, without a fade.
    func stand(as new: SkyDrift, in size: CGSize) {
        drift = new
        fill(size)
        if isLoaded { top.opacity = Float(new.opacity) }
    }

    func show(_ new: CGImage, fade: TimeInterval) {
        if fade == 0 {
            top.removeAllAnimations()
        } else if isLoaded {
            let over = CATransition()
            over.type = .fade
            over.duration = fade
            top.add(over, forKey: "fadeOver")
        } else {
            let come = CABasicAnimation(keyPath: "opacity")
            come.fromValue = 0
            come.duration = fade
            top.add(come, forKey: "come")
        }
        isLoaded = true
        image = new
        cart.sublayers?.forEach { $0.contents = new }
        top.opacity = Float(drift.opacity)
    }

    func leave(after fade: TimeInterval) {
        let go = CABasicAnimation(keyPath: "opacity")
        go.fromValue = top.presentation()?.opacity ?? top.opacity
        go.duration = fade
        top.opacity = 0
        CATransaction.begin()
        // The block keeps the layer until it is gone.
        CATransaction.setCompletionBlock { [top] in top.removeFromSuperlayer() }
        top.add(go, forKey: "go")
        CATransaction.commit()
    }

    /// Stands where it has come to after `travelled` seconds, and goes on from there if it `departed`.
    ///
    /// While it stands there is no animation at all, so nothing is left that could cost or run away.
    func run(from travelled: TimeInterval, departed: TimeInterval?) {
        let way = drift.way(at: travelled)
        cart.position = CGPoint(x: way.dx, y: way.dy)
        cart.transform = CATransform3DMakeTranslation(drift.sway?.offset(at: travelled) ?? 0, 0, 0)
        light.opacity = Float(drift.pulse?.still ?? 1)
        cart.removeAllAnimations()
        light.removeAllAnimations()
        guard let departed else { return }

        func start(_ animation: CAAnimation, turn: TimeInterval, on layer: CALayer, _ name: String) {
            animation.duration = turn
            animation.repeatCount = .infinity
            animation.isRemovedOnCompletion = false
            // It has been going since the moment 0.
            animation.beginTime = layer.convertTime(departed, from: nil)
            animation.timeOffset = travelled.truncatingRemainder(dividingBy: turn)
            layer.add(animation, forKey: name)
        }
        let turns = drift.turns
        if let turn = turns.across {
            let across = CABasicAnimation(keyPath: "position.x")
            (across.fromValue, across.toValue) = (0, drift.speed.dx > 0 ? drift.step.width : -drift.step.width)
            // So slow that half the pictures are enough, and a quarter for what goes less than a pixel in that time.
            if abs(drift.speed.dx) < 30 {
                let rate: Float = abs(drift.speed.dx) < 5 ? 15 : 30
                across.preferredFrameRateRange = CAFrameRateRange(minimum: rate / 2, maximum: rate, preferred: rate)
            }
            start(across, turn: turn, on: cart, "across")
        }
        if let turn = turns.down {
            let down = CABasicAnimation(keyPath: "position.y")
            (down.fromValue, down.toValue) = (0, drift.speed.dy > 0 ? drift.step.height : -drift.step.height)
            start(down, turn: turn, on: cart, "down")
        }
        if let sway = drift.sway, sway.period > 0 {
            let across = CAKeyframeAnimation(keyPath: "transform.translation.x")
            // A sine, close enough in sixteen steps.
            across.values = (0...16).map { sway.offset(at: Double($0) / 16 * sway.period) }
            across.calculationMode = .cubic
            start(across, turn: sway.period, on: cart, "sway")
        }
        if let pulse = drift.pulse, !pulse.course.isEmpty {
            let beats = pulse.course
            let shine = CAKeyframeAnimation(keyPath: "opacity")
            shine.values = beats.map(\.light)
            shine.keyTimes = beats.map { NSNumber(value: $0.time / pulse.period) }
            start(shine, turn: pulse.period, on: light, "pulse")
        }
    }
}

#if os(macOS)
private struct SkyLayersHost: NSViewRepresentable {
    let order: SkyMotor.Order

    func makeNSView(context: Context) -> HostView { HostView() }
    func updateNSView(_ view: HostView, context: Context) { view.order = order }

    final class HostView: NSView {
        private let motor = SkyMotor()
        var order: SkyMotor.Order? { didSet { needsLayout = true } }

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.addSublayer(motor.root)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not from a file") }

        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func layout() {
            super.layout()
            if let order { motor.show(order, in: bounds.size) }
        }
    }
}
#else
private struct SkyLayersHost: UIViewRepresentable {
    let order: SkyMotor.Order

    func makeUIView(context: Context) -> HostView { HostView() }
    func updateUIView(_ view: HostView, context: Context) { view.order = order }

    final class HostView: UIView {
        private let motor = SkyMotor()
        var order: SkyMotor.Order? { didSet { setNeedsLayout() } }

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            layer.addSublayer(motor.root)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not from a file") }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let order { motor.show(order, in: bounds.size) }
        }
    }
}
#endif
