import SwiftUI
import WeatherFrogKit

/// A low, wide screen, as a phone on its side: the chart and nothing else.
struct ChartOnlyView: View {
    let moment: Moment

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: moment.placeName)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if let note = moment.localTimeNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Color(.softText))
                }
                Spacer(minLength: 8)
                WeatherCreditView(credit: moment.credit, isCompact: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            // Nothing scrolls here, and larger text would take the chart's height.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            MeteogramView(forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now)
        }
        #if os(iOS)
        .toolbarVisibility(.hidden, for: .navigationBar)
        #endif
    }
}

/// The chart over the pages, so that it can be reached without turning the phone.
struct ChartSheet: View {
    let moment: Moment

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                MeteogramView(forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now)
                    .frame(maxHeight: 420)
                if let note = moment.localTimeNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Color(.softText))
                }
                WeatherCreditView(credit: moment.credit)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color(.page))
            .navigationTitle(moment.placeName)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .foregroundStyle(Color(.ink))
        #if os(macOS)
        .frame(minWidth: 340, idealWidth: 760, minHeight: 380, idealHeight: 440)
        #endif
    }
}
