import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The chart is worked out again for everything that shows on it, and for nothing else. What it is worked out from
/// does not know which hour is read.
struct GraphSubjectTests {
    /// What a page is handed, at 07:41 on a summer's day.
    private struct Page {
        var placeName = "Prague"
        var forecast = Self.forecast(.sun)
        var zone = "Europe/Prague"
        var now = SampleMood.sun.moment
        var format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        var credit = CreditModel.Credit.none
        var note: LocalizedStringResource?
        var pinned: Int?
        var hasClose = true
        var wide: WideStage?
        var size = CGSize(width: 874, height: 402)
        var safe = HourStage.Safe(top: 0, bottom: 21, sides: PageSides(leading: 62, trailing: 62))
        var typeSize = DynamicTypeSize.large
        var (isMirrored, isDark, hasIncreasedContrast) = (false, false, false)

        static func forecast(_ mood: SampleMood) -> Forecast {
            .sample(
                mood, at: Coordinate(latitude: 50.0755, longitude: 14.4378)!, date: SampleMood.sun.moment,
                timeZone: TimeZone(identifier: "Europe/Prague")!)
        }

        var subject: GraphSubject {
            GraphSubject(
                placeName: placeName, forecast: forecast, timeZone: TimeZone(identifier: zone)!, now: now,
                format: format, credit: credit, localTimeNote: note, pinned: pinned, hasClose: hasClose, wide: wide,
                size: size, safe: safe, typeSize: typeSize, isMirrored: isMirrored, isDark: isDark,
                hasIncreasedContrast: hasIncreasedContrast)
        }
    }

    private static func isNew(_ change: (inout Page) -> Void) -> Bool {
        var page = Page()
        change(&page)
        return page.subject != Page().subject
    }

    @Test func aPageHandedTheSameOnceMoreIsTheSame() {
        #expect(!Self.isNew { _ in })
        // A forecast of its own with the same numbers.
        #expect(!Self.isNew { $0.forecast = Page.forecast(.sun) })
    }

    @Test func minutesAreNothingNewAndAQuarterOfAnHourIs() {
        #expect(!Self.isNew { $0.now += 3 * 60 })
        #expect(Self.isNew { $0.now += 4 * 60 })
    }

    @Test func theHourTurns() {
        var (before, after) = (Page(), Page())
        before.now += 18 * 60
        after.now += 19 * 60
        #expect(before.subject != after.subject)
        // The new hour has begun for the chart, too, where the clocks are 45 minutes beside the others.
        #expect(after.subject.now == after.now)
        after.now += 45 * 60
        #expect(after.subject.now == after.now)
    }

    @Test func everythingThatShowsIsNew() {
        #expect(Self.isNew { $0.forecast = Page.forecast(.rain) })
        #expect(Self.isNew { $0.placeName = "Home" })
        #expect(Self.isNew { $0.zone = "Asia/Tokyo" })
        #expect(Self.isNew { $0.note = "Shown in local time" })
        #expect(Self.isNew { $0.credit = .unavailable })
        #expect(Self.isNew { $0.pinned = 30 })
        #expect(Self.isNew { $0.hasClose = false })
    }

    @Test func unitsAndLanguageAreNew() {
        var units = UnitChoices()
        units.temperature = .fahrenheit
        #expect(Self.isNew { $0.format = WeatherFormat(choices: units, locale: Locale(identifier: "en_GB")) })
        #expect(Self.isNew { $0.format = WeatherFormat(locale: Locale(identifier: "cs_CZ")) })
        // The same language with twelve hours on the clock.
        #expect(Self.isNew { $0.format = WeatherFormat(locale: Locale(identifier: "en_GB@hours=h12")) })
    }

    @Test func theLookIsNew() {
        #expect(Self.isNew { $0.isDark = true })
        #expect(Self.isNew { $0.hasIncreasedContrast = true })
        #expect(Self.isNew { $0.typeSize = .xLarge })
        #expect(Self.isNew { $0.isMirrored = true })
    }

    @Test func theRoomIsNew() {
        #expect(Self.isNew { $0.size = CGSize(width: 402, height: 874) })
        #expect(Self.isNew { $0.safe = HourStage.Safe(top: 62, bottom: 34) })
        #expect(Self.isNew {
            $0.wide = WideStage(size: CGSize(width: 1194, height: 834), hasPlacesOpen: false, isMac: false)
        })
    }

    @Test func whatExpiresGoesAtOnce() throws {
        var page = Page()
        let (whole, soon) = (page.forecast, page.now + 60)
        page.forecast = Forecast(
            place: whole.place, fetchedAt: whole.fetchedAt,
            current: Expiring(try #require(whole.current).value, expires: soon), hours: whole.hours, days: whole.days,
            warnings: whole.warnings)
        let before = page.subject
        #expect(before.forecast?.current != nil)
        // Within the same quarter of an hour.
        page.now = soon
        #expect(page.subject != before)
        #expect(page.subject.forecast?.current == nil && page.subject.forecast?.hours != nil)
        page.now += 30 * 86400
        #expect(page.subject.forecast == nil)
    }
}
