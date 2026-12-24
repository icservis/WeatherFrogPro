import Foundation

/// One day that has something to show on its own page.
public struct ForecastDay: Sendable, Hashable, Identifiable {
    /// Local midnight at the start of the day.
    public let date: Date
    /// `nil` when only hours are known for this day.
    public let forecast: DayForecast?

    public var id: Date { date }

    public init(date: Date, forecast: DayForecast?) {
        self.date = date
        self.forecast = forecast
    }

    /// Today and every later day that has a day entry or hours still to come, in order.
    /// Days are judged against `now`, so an older forecast drops yesterday after midnight.
    public static func days(
        from days: [DayForecast], hours: [HourForecast], timeZone: TimeZone, now: Date
    ) -> [ForecastDay] {
        let calendar = LocalHours.calendar(timeZone)
        let today = calendar.startOfDay(for: now)
        let entries = Dictionary(
            days.map { (calendar.startOfDay(for: $0.date), $0) }, uniquingKeysWith: { first, _ in first })
        let withHours = LocalHours.upcoming(hours, at: now).map { calendar.startOfDay(for: $0.date) }
        return Set(entries.keys).union(withHours)
            .filter { $0 >= today }
            .sorted()
            .map { ForecastDay(date: $0, forecast: entries[$0]) }
    }
}
