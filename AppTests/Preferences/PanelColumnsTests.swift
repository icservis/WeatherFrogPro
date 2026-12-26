import CoreGraphics
import Testing

struct PanelColumnsTests {
    /// The numbers of the drawing.
    @Test func theColumnsStandAsDrawn() {
        // "1019 hPa" and "Automatic (m/s)".
        let numbers = PanelColumns(hasNumbers: true, words: 76), names = PanelColumns(hasNumbers: false, words: 108)
        #expect(numbers.label == 116 && numbers.automatic == 116 && numbers.unit == 84)
        #expect(names.label == 116 && names.automatic == 168 && names.unit == 71)
    }

    /// The longest units the regions have, up to "Automaticky (palce)".
    @Test(arguments: [true, false], stride(from: 0, through: 150, by: 10).map { CGFloat($0) })
    func longWordsAreClearOfTheMark(hasNumbers: Bool, words: CGFloat) {
        let columns = PanelColumns(hasNumbers: hasNumbers, words: words)
        #expect(PanelColumns.inset + words + 4 + PanelColumns.mark + PanelColumns.markEnd <= columns.automatic)
        let row = columns.label + columns.automatic + 4 * columns.unit + 5 * PanelColumns.spacing
        // Up to where the words of the last tile begin to leave the margin of the window.
        #expect(row <= 598)
        // "Temperature" is 96 wide.
        if words <= (hasNumbers ? 106 : 150) { #expect(columns.label >= 97) }
    }
}
