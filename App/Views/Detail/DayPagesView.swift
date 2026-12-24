import SwiftUI
import WeatherFrogKit

/// One page per day, today first, turned sideways.
struct DayPagesView: View {
    let moment: Moment
    let weather: WeatherModel
    @Binding var selection: Date?

    @State private var isListing = false
    @State private var isCharting = false

    var body: some View {
        let days = moment.days
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(days) { day in
                    DayPageView(
                        moment: moment, day: day, days: days, weather: weather,
                        selection: $selection, isListing: $isListing)
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $selection)
        .scrollIndicators(.hidden)
        // A bar at the side, as on iPhone Duo, takes room from the page. The scroll view would show the
        // next day under it.
        .mask { Rectangle().ignoresSafeArea(edges: .vertical) }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Chart", systemImage: "chart.xyaxis.line") { isCharting = true }
                    .disabled(moment.forecast.hours == nil)
            }
        }
        .sheet(isPresented: $isListing) {
            TenDaySheet(moment: moment, days: days, selection: $selection)
        }
        .sheet(isPresented: $isCharting) {
            ChartSheet(moment: moment)
        }
    }
}

private struct DayPageView: View {
    let moment: Moment
    let day: ForecastDay
    let days: [ForecastDay]
    let weather: WeatherModel
    @Binding var selection: Date?
    @Binding var isListing: Bool

    var body: some View {
        let isToday = moment.isToday(day)
        ScrollView {
            VStack(spacing: 0) {
                DaySkyView(
                    moment: moment, day: day, days: days, isToday: isToday,
                    selection: $selection, isListing: $isListing)
                VStack(spacing: 16) {
                    if isToday {
                        WarningList(report: moment.forecast.warnings?.value)
                    }
                    DayPartsView(day: day, allHours: moment.hours, timeZone: moment.timeZone, now: moment.now)
                    WeatherCreditView(credit: moment.credit)
                    HourList(day: day, allHours: moment.hours, timeZone: moment.timeZone, now: moment.now)
                    SunLine(day: day.forecast, hours: moment.hours, timeZone: moment.timeZone)
                    if isToday {
                        WarningNote(
                            report: moment.forecast.warnings?.value, checkedAt: moment.warningsCheckedAt,
                            timeZone: moment.timeZone)
                    }
                    #if DEBUG
                    DataCheckIfAsked(forecast: moment.forecast, timeZone: moment.timeZone)
                    #endif
                }
                .padding()
                .frame(maxWidth: 640)
            }
            .frame(maxWidth: .infinity)
        }
        .refreshable { await weather.refresh() }
    }
}
