import CoreGraphics
import Observation
import WeatherFrogKit

/// What a wide page keeps through the first moment of a place. An answer from the store is there long before that is
/// over, and then neither a sign nor another sky flashes up.
@MainActor @Observable
final class WideHold {
    /// How the page stood when it last told something.
    struct Rest: Equatable {
        var stage: WideStage
        var frogX: CGFloat
        var sky: PageSky
        /// Of the sky, which stays a moment longer than the numbers.
        var weather: SkyWeather?
    }

    /// The place whose first moment is over.
    private var settled: Place.ID?
    /// The one whose weather was shown last.
    @ObservationIgnored private var seen: Place.ID?
    /// The one whose weather stands there now.
    @ObservationIgnored private var shown: Place.ID?
    @ObservationIgnored var rest: Rest?
    @ObservationIgnored private var hasSky = false
    @ObservationIgnored private var skies = 0
    /// When the page last began to tell something else.
    @ObservationIgnored private var turned: ContinuousClock.Instant?

    func isQuiet(for place: Place.ID?) -> Bool { place == nil || settled != place }

    /// The weather on the page is that of this place already, and what comes now is only newer.
    func isShowing(_ place: Place.ID?) -> Bool { place != nil && shown == place }

    /// To be called for each place, and when its weather comes or goes.
    /// - Parameters:
    ///   - first: how long nothing is said of a new place.
    ///   - again: the same where a forecast has run out. Its numbers are gone already, and only an answer that comes
    ///     at once, such as that there is no connection, is still waited for.
    func follow(
        _ place: Place.ID?, hasWeather: Bool, first: Duration = .milliseconds(400),
        again: Duration = .milliseconds(150)
    ) async {
        shown = hasWeather ? place : nil
        if hasWeather {
            seen = place
            settled = nil
        } else if isQuiet(for: place) {
            guard (try? await Task.sleep(for: seen == place ? again : first)) != nil else { return }
            settled = place
        }
    }

    /// To be called when something else is told, or the weather is there.
    func turn(at time: ContinuousClock.Instant = .now) { turned = time }

    /// The page is on its way from one to the next. Its new words and warnings are measured only then, and what
    /// follows from their height goes the same way.
    func isTurning(at time: ContinuousClock.Instant = .now) -> Bool {
        turned.map { time - $0 < .milliseconds(560) } ?? false
    }

    /// The number of the sky with weather: another one begins whenever there was none.
    func sky(isThere: Bool) -> Int {
        if isThere, !hasSky { skies += 1 }
        hasSky = isThere
        return skies
    }

    /// Until something is told the rim stays where it was.
    func stage(_ stage: WideStage, in scene: PageScene?) -> WideStage {
        guard scene?.isQuiet == true, let rest else { return stage }
        var stage = stage
        stage.warnings = rest.stage.warnings
        stage.wordsFoot = rest.stage.wordsFoot
        stage.wordsEnd = rest.stage.wordsEnd
        stage.hasSnow = rest.stage.hasSnow
        return stage
    }

    /// And the frog with it.
    func number(_ number: WideNumber, in scene: PageScene?) -> WideNumber {
        guard scene?.isQuiet == true, let rest else { return number }
        var number = number
        number.frogX = rest.frogX
        return number
    }
}
