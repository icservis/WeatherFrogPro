import SwiftUI
import WeatherFrogKit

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
