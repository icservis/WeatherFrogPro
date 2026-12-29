import CoreGraphics
import Testing

struct MapLayoutTests {
    private func spot(_ id: String, _ x: CGFloat, _ y: CGFloat, width: CGFloat = 90) -> PlaceSpot<String> {
        PlaceSpot(id: id, point: CGPoint(x: x, y: y), label: CGSize(width: width, height: 27))
    }

    @Test func aLabelStandsAfterItsPointUnlessItWouldBeCut() {
        let sides = LabelSide.sides(
            of: [spot("Reykjavík", 41, 158), spot("Moscow", 380, 260), spot("wide", 200, 400, width: 300),
                spot("Longyearbyen", 200, 90)],
            pin: nil, free: [CGRect(x: 0, y: 0, width: 402, height: 84)], width: 402)
        #expect(sides == ["Reykjavík": .trailing, "Moscow": .leading, "wide": LabelSide.none,
            // Not under the title.
            "Longyearbyen": LabelSide.none])
    }

    @Test func aLabelNeverLiesOnApplesMark() {
        let mark = CGRect(x: 0, y: 416, width: 130, height: 36)
        #expect(LabelSide.sides(of: [spot("Sevilla", 20, 430)], pin: nil, free: [mark], width: 402)
            == ["Sevilla": LabelSide.none])
        #expect(LabelSide.sides(of: [spot("Sevilla", 140, 430)], pin: nil, free: [mark], width: 402)
            == ["Sevilla": .trailing])
    }

    @Test func aPointThatComesToLieOnApplesMarkIsNotDrawn() {
        let mark = CGRect(x: 16, y: 418, width: 102, height: 20)
        let sides = LabelSide.sides(
            of: [spot("Sevilla", 90, 430), spot("Lisbon", 60, 410), spot("Rome", 160, 430), spot("Paris", 60, 390)],
            pin: nil, free: [], mark: mark, width: 402)
        #expect(sides["Sevilla"] == .hidden && sides["Lisbon"] == .hidden)
        #expect(sides["Rome"] == .trailing && sides["Paris"] == .trailing)
        // The pin is larger.
        #expect(LabelSide.isPin(CGPoint(x: 129, y: 430), on: mark))
        #expect(!LabelSide.isPin(CGPoint(x: 131, y: 430), on: mark))
    }

    @Test func labelsMakeRoomForEachOtherAndForThePin() {
        let near = [spot("Prague", 200, 300), spot("Brno", 220, 306)]
        #expect(LabelSide.sides(of: near, pin: nil, free: [], width: 402) == ["Prague": .leading, "Brno": .trailing])
        #expect(LabelSide.sides(of: [spot("Prague", 200, 300)], pin: CGPoint(x: 230, y: 310), free: [], width: 402)
            == ["Prague": .leading])
        #expect(LabelSide.sides(
            of: [spot("Prague", 200, 300)], pin: CGPoint(x: 230, y: 310), free: [], width: 250) == ["Prague": .leading])
    }

    @Test func thePlaceFirstInTheListGetsTheRoom() {
        let one = [spot("a", 200, 300), spot("b", 200, 300)]
        let sides = LabelSide.sides(of: one, pin: nil, free: [], width: 402)
        #expect(sides["a"] == .trailing && sides["b"] == .leading)
        let crowd = ["a", "b", "c"].map { spot($0, 200, 300) }
        #expect(LabelSide.sides(of: crowd, pin: nil, free: [], width: 402)["c"] == LabelSide.none)
    }

    @Test func theFormStandsOnTheKeyboardAsDrawn() {
        let rest = MapFormStand(content: 272, sheet: 724, keyboard: 0, hasLargeText: false)
        #expect(rest.covered == 272 && rest.height == 272 && rest.lift == 0)
        let typing = MapFormStand(content: 272, sheet: 724, keyboard: 336, hasLargeText: false)
        #expect(typing.lift == 262 && typing.height == 272)
        // The map does not move for it.
        #expect(typing.covered == rest.covered)
    }

    /// iPhones of 667 and 693 points, with and without a row of suggestions, and a tall one.
    @Test func applesMarkGoesUpWithTheFormWhereItHasRoom() {
        func mark(_ stand: MapFormStand) -> CGRect { stand.applesMark(width: 402, isRightToLeft: false) }
        let rest = MapFormStand(content: 272, sheet: 724, keyboard: 0, hasLargeText: false)
        let typing = MapFormStand(content: 272, sheet: 724, keyboard: 336, hasLargeText: false)
        #expect(rest.rise == 0 && typing.rise == 262)
        #expect(mark(typing).maxY < 724 - typing.lift - typing.height && mark(typing).minY > MapFormStand.head)
        #expect(rest.roomMiddle == rest.middle(width: 402).y)
        #expect(rest.top == MapFormStand.head && typing.top == 81)
        // Nothing is seen of the map.
        let low = MapFormStand(content: 272, sheet: 517, keyboard: 260, hasLargeText: false)
        #expect(low.lift > 0 && low.rise == 0 && mark(low) == mark(MapFormStand(
            content: 272, sheet: 517, keyboard: 0, hasLargeText: false)))
    }

    @Test(arguments: [(517.0, 260.0), (517, 304), (543, 336), (806, 336)])
    func theFieldIsNeverUnderTheTitleOrTheKeyboard(sheet: CGFloat, keyboard: CGFloat) {
        let stand = MapFormStand(content: 272, sheet: sheet, keyboard: keyboard, hasLargeText: false)
        let top = sheet - stand.height - stand.lift
        #expect(top >= MapFormStand.head)
        // The field ends 116 under the form's edge.
        #expect(top + 116 <= sheet - keyboard)
    }

    @Test func theLargestTextScrollsInTwoThirdsOfTheSheet() {
        let rest = MapFormStand(content: 900, sheet: 720, keyboard: 0, hasLargeText: true)
        #expect(rest.height == 480 && rest.covered == 480)
        let typing = MapFormStand(content: 900, sheet: 720, keyboard: 336, hasLargeText: true)
        #expect(typing.lift == 336 && typing.height == 300 && typing.covered == 480)
    }

    /// The largest text on iPhones of 874, 956, 667 and 693 points, whose title has two or three lines.
    @Test(arguments: [(724.0, 183.0, 402.0), (806, 183, 440), (517, 183, 375), (543, 250, 320)])
    func theLargestTextLeavesRoomBetweenTheTitleAndTheForm(sheet: CGFloat, head: CGFloat, width: CGFloat) {
        let rest = MapFormStand(content: 900, sheet: sheet, keyboard: 0, head: head, hasLargeText: true)
        let mark = rest.applesMark(width: width, isRightToLeft: false)
        #expect(mark.minY > head)
        // With less MapKit leaves its mark out.
        #expect(sheet - rest.covered - MapFormStand.air - head >= 100)
        #expect(!rest.isOverTitle)
        // Enough of the form to see that it goes on.
        #expect(rest.height >= sheet / 3)
        // The pin in the middle of the map is under the title and beside the mark.
        let middle = rest.middle(width: width)
        #expect(middle.y - 12 > head && middle.y + 12 < sheet - rest.covered)
        #expect(!LabelSide.isPin(middle, on: mark))
    }

    @Test func theMiddleIsWhereTheMapWasOpened() {
        let stand = MapFormStand(content: 272, sheet: 724, keyboard: 0, hasLargeText: false)
        // Of what MapKit counts as free: from 84 under the edge to 9 over the form.
        #expect(stand.middle(width: 402) == CGPoint(x: 201, y: 263.5))
    }

    /// While a name is typed the form needs the room of a title with several lines, which goes.
    @Test func theTitleGivesWayOnlyToAFormThatReachesIt() {
        let large = MapFormStand(content: 900, sheet: 724, keyboard: 336, head: 183, hasLargeText: true)
        #expect(large.height == 304 && large.isOverTitle)
        #expect(!MapFormStand(content: 272, sheet: 724, keyboard: 336, hasLargeText: false).isOverTitle)
        #expect(MapFormStand(content: 320, sheet: 543, keyboard: 336, head: 130, hasLargeText: false).isOverTitle)
    }

    @Test func applesMarkAndTheButtonChangeSidesWithTheLanguage() {
        let stand = MapFormStand(content: 272, sheet: 724, keyboard: 0, hasLargeText: false)
        #expect(stand.applesMark(width: 402, isRightToLeft: false) == CGRect(x: 16, y: 418, width: 102, height: 20))
        #expect(stand.applesMark(width: 402, isRightToLeft: true) == CGRect(x: 284, y: 418, width: 102, height: 20))
        #expect(stand.roundButton(width: 402, isRightToLeft: false) == CGRect(x: 342, y: 396, width: 44, height: 44))
        #expect(stand.roundButton(width: 402, isRightToLeft: true) == CGRect(x: 16, y: 396, width: 44, height: 44))
    }
}
