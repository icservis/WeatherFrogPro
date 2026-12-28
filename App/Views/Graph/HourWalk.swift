import Foundation

/// Which hour is read, and the wish to read another one. The page keeps it; `HourScroller` moves the hours.
struct HourWalk: Sendable, Hashable {
    enum Wish: Sendable, Hashable {
        /// Rolls there in so many seconds.
        case roll(to: Int, seconds: Double)
        /// Rolls on from where the hours are going already, so that no key pressed quickly is lost.
        case step(by: Int)
        case stand(at: Int)
    }

    /// Changes once an hour and never in between.
    private(set) var hour: Int
    private(set) var wish: Wish?
    /// Where the hours roll to after a tap, a key or "Now". A page that takes over meanwhile stands there.
    var aim: Int?
    /// When the first hour of the chart begins.
    private var start: Date?

    init(at hour: Int = 0) { self.hour = hour }

    static let tapSeconds = 0.42
    static let nowSeconds = 0.6

    mutating func go(to hour: Int, seconds: Double = tapSeconds) { wish = .roll(to: hour, seconds: seconds) }
    mutating func goToNow() { go(to: 0, seconds: Self.nowSeconds) }
    mutating func go(by hours: Int) { wish = .step(by: hours) }

    /// The same hour of the clock has another place, as after a new forecast. Nothing rolls.
    mutating func stand(at hour: Int) { (self.hour, wish) = (hour, .stand(at: hour)) }

    /// The chart begins at another hour, because one has passed or new weather has come. The same hour of the clock
    /// stays under the line, and Now stays Now. An hour that is over gives way to it.
    mutating func begin(at start: Date) {
        defer { self.start = start }
        guard let old = self.start, old != start, hour > 0 else { return }
        stand(at: max(hour - Int((start.timeIntervalSince(old) / 3600).rounded()), 0))
    }

    mutating func read(_ hour: Int) { self.hour = hour }

    /// On a page where nothing rolls the hours are already where they were going.
    mutating func arrive() {
        if let aim { hour = aim }
        aim = nil
    }

    mutating func takeWish() -> Wish? {
        defer { wish = nil }
        return wish
    }
}
