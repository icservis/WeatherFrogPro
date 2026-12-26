import CoreGraphics

/// The columns of the units in the Mac's settings: the name of the quantity, "Automatic", and the units.
/// All four quantities have the same.
struct PanelColumns: Sendable, Hashable {
    let label, automatic, unit: CGFloat

    static let spacing: CGFloat = 4
    /// The words in a tile, from its beginning.
    static let inset: CGFloat = 14
    /// The check mark, which is a little narrower, and what is left after it.
    static let mark: CGFloat = 13
    static let markEnd: CGFloat = 8
    /// The last tile reaches as far beyond the margin of the window as its words are inside it.
    private static let row: CGFloat = 598
    private static let units: CGFloat = 4

    /// - Parameters:
    ///   - words: the widest text that an automatic tile has beside its check mark. Some units are too long for the
    ///     tile as drawn, such as "30.09 inHg". The name of the quantity makes room for them.
    init(hasNumbers: Bool, words: CGFloat) {
        unit = hasNumbers ? 84 : 71
        // Beside a number the check mark stands higher than the unit, and may come closer.
        let gap: CGFloat = hasNumbers ? 4 : 6
        automatic = max(
            hasNumbers ? 116 : 168, (Self.inset + words + gap + Self.mark + Self.markEnd).rounded(.up))
        label = min(116, Self.row - automatic - Self.units * unit - (Self.units + 1) * Self.spacing)
    }
}
