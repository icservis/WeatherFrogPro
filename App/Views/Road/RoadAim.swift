/// Whether the map shows what it was sent to, and what is to be done where it does not.
///
/// While a window gets another size, MapKit takes another scale by itself, also after it had the right one. So it is
/// asked again, but not for ever: a road half around the world is larger than a map can show.
struct RoadAim: Sendable, Hashable {
    enum Answer: Sendable, Hashable {
        /// It shows what it was sent to.
        case right
        /// It is to be sent there once more.
        case again
        /// What it shows counts from now on.
        case taken
    }

    static let mostAsks = 3
    /// How often the map was asked again since it was last sent somewhere.
    private(set) var asks = 0

    /// For a map that rests. Once it was asked often enough, whatever it shows is taken, also later: it may have been
    /// on its way after all, and nobody calls it back from the right place.
    mutating func answer(isRight: Bool, byPerson: Bool) -> Answer {
        if isRight {
            asks = 0
            return .right
        }
        if byPerson || asks == Self.mostAsks { return .taken }
        asks += 1
        return .again
    }
}
