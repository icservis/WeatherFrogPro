import CoreGraphics
import Testing
import WeatherFrogKit

struct SheetPlanTests {
    @Test(arguments: SheetWindow.all)
    func everythingStandsWhereItWasMeasured(_ window: SheetWindow) throws {
        let stage = window.stage
        let plan = try SheetWeather(.sun).plan(stage, SheetLanguage(name: "en"), note: 250)
        #expect(abs(stage.rim + plan.hoursTop - 33 - window.hours.y) <= 1)
        #expect(abs(plan.hoursTop + WideHours.height(line: plan.hoursLine, text: 1) - window.hours.height) <= 1)
        #expect(abs(stage.rim + plan.daysTop - window.days.y) <= 1)
        #expect(abs(plan.daysHeight - window.days.height) <= 1.5)
        #expect(abs(stage.dayWidth - window.column) <= 0.1)
    }

    @Test(arguments: SheetWindow.all)
    func everythingFitsWithoutWarnings(_ window: SheetWindow) throws {
        let plan = try SheetWeather(.sun).plan(window.stage, SheetLanguage(name: "en"))
        #expect(plan.height == window.stage.rest)
        #expect(plan.nowGap >= 0)
    }

    @Test(arguments: SheetWindow.all)
    func manyWarningsLetThePageScroll(_ window: SheetWindow) throws {
        var stage = window.stage
        stage.warnings = 600
        let plan = try SheetWeather(.sun).plan(stage, SheetLanguage(name: "en"))
        // The page reads from it that the mark needs a row of its own.
        #expect(plan.height > stage.rest)
        #expect(!plan.isAside)
        #expect(plan.daysHeight >= 174)
    }

    @Test(arguments: SheetWindow.all)
    func anOpenDayNeverMakesTheSheetLower(_ window: SheetWindow) throws {
        let weather = try SheetWeather(.rain)
        for language in SheetLanguage.all {
            let plan = weather.plan(window.stage, language)
            for day in weather.words(language) {
                let opened = plan.opened(river: plan.form.riverTop(day), hasButton: day.hasHours)
                #expect(opened.height >= plan.height - 0.01)
                #expect(opened.days - 24 - plan.form.riverTop(day) >= 40, "The river is still one")
            }
        }
    }
}
