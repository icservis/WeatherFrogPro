import CoreGraphics
import Testing
import WeatherFrogKit

struct DayFormTests {
    private static let moods = SampleMood.allCases

    @Test(arguments: SheetWindow.all)
    func theFormIsTheOneOfTheTable(_ window: SheetWindow) throws {
        let form = try SheetWeather(.sun).plan(window.stage, SheetLanguage(name: "en")).form
        #expect(form.kind == window.form)
    }

    @Test(arguments: SheetWindow.all, SheetLanguage.all)
    func openAndClosedDaysTakeTheRoomThereIs(_ window: SheetWindow, _ language: SheetLanguage) throws {
        for mood in Self.moods {
            let form = try SheetWeather(mood).plan(window.stage, language).form
            let room = window.stage.page - 2 * window.stage.margin + 2 * SheetPlan.overhang
            #expect(form.closed >= 45)
            #expect(form.closed <= window.stage.dayWidth + 0.01)
            #expect(form.kind == .place || 9 * form.closed + form.open <= room + 0.5)
        }
    }

    /// What must hold in every window for each of the ten days.
    @Test(arguments: SheetWindow.all, SheetLanguage.all)
    func theWordsOfEveryDayHaveRoom(_ window: SheetWindow, _ language: SheetLanguage) throws {
        let type = WideType(scale: 1)
        for mood in Self.moods {
            let weather = try SheetWeather(mood)
            let plan = weather.plan(window.stage, language)
            let form = plan.form
            for day in weather.words(language) {
                let widths = day.parts.map { part in
                    let symbol = form.hasSymbols ? 4 + DayWidths.symbolWidth(part.symbolName, type) : 0
                    return max(type.body.width(part.name), type.name.width(part.temperature) + symbol)
                }
                let parts = widths.reduce(-form.gap) { $0 + $1 + form.gap }
                let head = max(parts, day.head.map { $0.width(type) }.max() ?? 0)
                let facts = day.facts.map { $0.width(type) }.max() ?? 0
                switch form.kind {
                case .side:
                    #expect(form.closed + 8 + head + 20 + facts + 8 <= form.open + 0.5, "\(mood) \(day.head[0].text)")
                    #expect(form.riverTop(day) >= CGFloat(day.facts.count) * 20 + 10)
                case .place, .over:
                    // The parts are never broken in two, only their row may be.
                    #expect((widths.max() ?? 0) <= form.words, "\(mood) \(day.head[0].text)")
                    #expect((day.shortFacts.flatMap { $0.text.split(separator: " ") }
                        .map { type.strong.width(String($0)) }.max() ?? 0) <= form.words)
                }
            }
        }
    }

    @Test func nothingStandsOnTheFold() throws {
        let stage = WideStage(
            size: CGSize(width: 951, height: 669), hasPlacesOpen: false, isMac: false, bar: 84, fold: 475.5)
        let plan = try SheetWeather(.sun).plan(stage, SheetLanguage(name: "en"))
        let band = try #require(stage.foldBand)
        let fold = (band.lowerBound - stage.daysX)...(band.upperBound - stage.daysX)
        #expect(plan.form.kind == .place)
        for open in 0..<10 {
            let columns = RiverColumns(
                count: 10, column: plan.form.closed, open: (open, plan.form.open), top: 110, height: 180, fold: fold)
            for left in columns.lefts {
                #expect(left + columns.column <= fold.lowerBound + 0.01 || left >= fold.upperBound - 0.01)
            }
        }
        #expect(stage.valuesX >= band.upperBound)
    }

    @Test func thingsFollowEachOtherLineAfterLine() {
        #expect(Flow.rows([50, 50, 50], gap: 10, width: 110) == [[0, 1], [2]])
        #expect(Flow.rows([200], gap: 10, width: 110) == [[0]])
        #expect(Flow.rows([], gap: 10, width: 110) == [])
    }
}
