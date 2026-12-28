import Foundation
import WeatherFrogKit
import WidgetKit

struct PlaceEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
}

struct WidgetProvider: AppIntentTimelineProvider {
    /// Shown for a moment before anything is known: no weather, so nothing that could be wrong.
    func placeholder(in context: Context) -> PlaceEntry {
        PlaceEntry(date: .now, content: WidgetContent(state: .asleep))
    }

    func snapshot(for intent: PlaceWidgetIntent, in context: Context) async -> PlaceEntry {
        let now = Date.now
        switch await place(for: intent, at: now) {
        case .none: return PlaceEntry(date: now, content: .noPlace)
        case .removed: return PlaceEntry(date: now, content: .removedPlace)
        case .unread: return PlaceEntry(date: now, content: WidgetContent(state: .asleep))
        case .found(let place):
            // Quickly: whatever is stored is good enough here.
            let answer = try? await WidgetServices.provider.forecast(at: place.coordinate, needing: .hours)
            let forecast = await WidgetServices.provider.lastForecast(at: place, after: answer)
            return entries(place, WidgetTimeline(place: place, forecast: forecast, now: now, failures: 0))[0]
        }
    }

    func timeline(for intent: PlaceWidgetIntent, in context: Context) async -> Timeline<PlaceEntry> {
        let now = Date.now
        let place: Place
        switch await self.place(for: intent, at: now) {
        case .found(let found): place = found
        case .none: return Timeline(entries: [PlaceEntry(date: now, content: .noPlace)], policy: .never)
        case .removed: return Timeline(entries: [PlaceEntry(date: now, content: .removedPlace)], policy: .never)
        case .unread:
            // As on a device that has not been unlocked yet. The place may well be there the next time.
            return Timeline(
                entries: [PlaceEntry(date: now, content: WidgetContent(state: .asleep))],
                policy: .after(now.addingTimeInterval(WidgetTimeline.failurePause)))
        }
        let provider = WidgetServices.provider
        let answer = try? await provider.forecast(at: place.coordinate, needing: WidgetTimeline.need(at: now))
        let isNew = await provider.hasJustAnswered(at: place.coordinate)
        // The answer may have taken a while.
        let start = max(now, Date.now)
        let failures = WidgetFailures.note(
            isAnswered: WidgetTimeline.isAnswered(by: answer, isNew: isNew, at: now), at: start,
            in: WidgetServices.failures)
        // To show an old forecast is still a failure, so the widget goes on asking.
        let forecast = await provider.lastForecast(at: place, after: answer)
        let timeline = WidgetTimeline(place: place, forecast: forecast, now: start, failures: failures)
        return Timeline(entries: entries(place, timeline), policy: .after(timeline.reload))
    }

    private func place(for intent: PlaceWidgetIntent, at now: Date) async -> WidgetPlace {
        let book = WidgetServices.book()
        let choice = WidgetPlace(intent.place?.id, in: book)
        guard let book, case .found(let place) = choice else { return choice }
        return .found(await WidgetServices.current(place, in: book, at: now))
    }

    private func entries(_ place: Place, _ timeline: WidgetTimeline) -> [PlaceEntry] {
        timeline.entries.map { entry in
            PlaceEntry(date: entry.date, content: WidgetContent(
                place: place, forecast: entry.forecast, at: entry.date, madeAt: entry.madeAt,
                timeZone: timeline.timeZone, source: WidgetServices.source, format: WidgetServices.format))
        }
    }
}
