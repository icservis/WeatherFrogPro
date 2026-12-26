import CoreGraphics
import Testing

struct WarningColumnsTests {
    private let type = WideType(scale: 1)
    private let storm = WarningColumns.Words(
        title: "Sample warning: violent thunderstorms",
        rest: ["Sample region", "Severity: extreme", "Sample Weather Service", "Details of the warning"])
    private let gusts = WarningColumns.Words(
        title: "Sample warning: strong gusts",
        rest: ["Severity: minor", "Sample Weather Service", "Details of the warning"])
    private let flood = WarningColumns.Words(
        title: "Sample warning: heavy rain may flood streets, cellars and underpasses, and small streams may rise "
            + "quickly. Keep away from water and follow local advice.",
        rest: ["Sample region", "Severity: severe", "Sample Flood Office", "Details of the warning"])

    private func columns(_ warnings: [WarningColumns.Words], page: CGFloat, hands: ClosedRange<CGFloat>? = nil)
        -> WarningColumns {
        WarningColumns(
            warnings, page: page, margin: page < 828 ? 28 : 32, isNarrow: page < 828, hands: hands, type: type)
    }

    @Test func threeWarningsAreAsHighAsDrawn() {
        let three = columns([storm, gusts, flood], page: 892)
        #expect(three.count == 2)
        #expect(three.column == 398)
        #expect(abs(three.height - 332) <= 1)
        #expect(abs(three.visible - 292) <= 1)
    }

    @Test(arguments: [500, 667, 744, 834, 892, 1138] as [CGFloat])
    func moreWarningsNeedNoLessRoom(_ page: CGFloat) {
        var last: CGFloat = 0
        for count in 1...6 {
            let warnings = (0..<count).map { [storm, gusts, flood][$0 % 3] }
            let made = columns(warnings, page: page)
            #expect(made.height >= last)
            #expect(made.count <= count)
            #expect(made.column >= 330 || made.count == 1)
            last = made.height
        }
    }

    @Test func aColumnGrowsWithTheText() {
        let warnings = [storm, gusts, flood]
        #expect(columns(warnings, page: 1138).count == 3)
        let large = WarningColumns(warnings, page: 1194, margin: 32, isNarrow: false, type: WideType(scale: 53 / 17))
        #expect(large.count == 1)
    }

    @Test func aTitleKeepsClearOfTheHands() {
        #expect(columns([gusts], page: 892, hands: 500...880).top == 18)
        #expect(columns([gusts], page: 892, hands: 200...580).top == 28)
        #expect(columns([gusts], page: 744, hands: 450...700).top == 15)
    }
}
