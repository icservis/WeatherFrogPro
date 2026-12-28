import SwiftUI
import WeatherFrogKit

/// How the weather of a page gives way to a newer one of the same place.
///
/// What was just measured fades in, as fast as its clouds come. Where a measurement has run out and the forecast stands
/// in for it, all changes at once: no number stays longer than it holds.
struct WeatherFade: Equatable {
    /// What the colours are those of.
    var sky: SkyWeather?
    /// Whose weather it is, where one page shows that of one place after another.
    var place: Place.ID?
    /// `nil` while nothing old may be seen under the new.
    var animation: Animation?
    /// How the rim goes to its new place meanwhile, `nil` while it only follows its page.
    var glide: Animation?

    /// As the clouds, see `SkyMotor`.
    static let usual = Animation.easeInOut(duration: SkyMotor.fade)
    /// For a rim that can rise far. The new clouds end a little under its new place, and it is over that before they
    /// are seen.
    static let rising = Animation.easeOut(duration: SkyMotor.fade)

    init() {}

    /// - Parameter isSamePlace: the page showed weather of this place before. Nothing of another one may stand under
    ///   the name of this.
    init(to headline: Headline?, sky: SkyWeather?, isSamePlace: Bool = true) {
        self.sky = sky
        if case .current = headline?.source, isSamePlace { animation = Self.usual }
    }

    /// For what changes beside the words and numbers that fade over. Without a fade the page keeps the way it has for
    /// that, such as the one in which the first weather of a chosen place comes.
    /// - Parameter isStill: it is in its new place at once.
    func carry(_ transaction: inout Transaction, isStill: Bool = false) {
        guard let animation, !transaction.disablesAnimations else { return }
        transaction.animation = isStill ? nil : animation
    }
}

/// Whether newer weather is fading in, whose size is measured only once it stands there. Nothing observes it.
@MainActor
final class WeatherRenewal<Told: Equatable> {
    private var told: Told?
    private var began: ContinuousClock.Instant?

    /// To be called with what a page is about to show. The first is not newer than any.
    func follow(_ told: Told, _ fade: WeatherFade, at time: ContinuousClock.Instant = .now) {
        guard self.told != told else { return }
        began = self.told == nil || fade.animation == nil ? nil : time
        self.told = told
    }

    func isRunning(at time: ContinuousClock.Instant = .now) -> Bool {
        began.map { time - $0 < .seconds(SkyMotor.fade) } ?? false
    }
}

extension EnvironmentValues {
    @Entry var weatherFade = WeatherFade()
}

/// What VoiceOver reads of something that fades over. It stays, or whoever stands on it would lose the place with every
/// change, for of what fades one goes and another one comes.
struct ReadingPlace: View {
    /// `nil` for that of whatever it lies on.
    var size: CGSize?
    let label: Text

    var body: some View {
        Color.clear
            .frame(width: size?.width, height: size?.height)
            .accessibilityElement()
            .accessibilityLabel(label)
            .allowsHitTesting(false)
    }
}

extension View {
    /// When something else is told here it fades in over what stood in its place.
    /// - Parameter told: what is read. The size it is drawn at does not count, or a window that grows would leave a
    ///   trail of old numbers.
    func fadesOver(_ told: some Hashable) -> some View {
        FadesOver(told: told, content: self)
    }

    /// Words that fade over, with their `ReadingPlace`. Those that stay the same only take on the new colour, also
    /// where they are in their new place at once.
    func reads(_ text: String) -> some View {
        accessibilityHidden(true)
            .overlay {
                ReadingPlace(label: Text(verbatim: text))
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityHidden(text.isEmpty)
            }
            .recolorsInPlace()
    }

    /// For what is within a view that is in its new place at once.
    func recolorsInPlace() -> some View { recolors().geometryGroup() }

    /// The colours of a sky go over into those of the next one.
    func recolors() -> some View {
        modifier(Recolors())
    }
}

private struct FadesOver<Told: Hashable, Content: View>: View {
    let told: Told
    let content: Content

    @Environment(\.weatherFade) private var fade

    var body: some View {
        // The outer one keeps the way in which another place comes to itself: whoever takes all of this away has a
        // way of their own.
        ZStack {
            ZStack(alignment: .topLeading) {
                // Not with `id(_:)` alone: what goes would be handed the new content as well, and show that.
                ForEach(CollectionOfOne(Saying(id: told, content: content))) { saying in
                    saying.content.transition(Passing())
                }
            }
            .animation(fade.animation, value: told)
            // Under another name nothing is left of it, however far it had got.
            .id(fade.place)
            .transition(.identity)
        }
    }

    private struct Saying: Identifiable {
        let id: Told
        let content: Content
    }
}

private struct Recolors: ViewModifier {
    @Environment(\.weatherFade) private var fade

    func body(content: Content) -> some View {
        content.transaction(value: fade.sky) { fade.carry(&$0) }
    }
}

/// Fades, and is not read out any more once it goes.
private struct Passing: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .allowsHitTesting(phase != .didDisappear)
            .accessibilityHidden(phase == .didDisappear)
    }
}
