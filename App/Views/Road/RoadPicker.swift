import SwiftUI

/// The system's day and time for leaving, beside the time that was tapped or on a small sheet of a phone.
struct RoadPicker: View {
    let leaving: Date
    let choice: ClosedRange<Date>
    let zone: TimeZone
    let palette: Palette
    let leave: (Date) -> Void

    @State private var height: CGFloat = 480
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack {
                    Text("Leave", comment: "On a drive, before the time at which one leaves.")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .frame(minHeight: 44)
                }
                DatePicker(selection: date, in: choice) {
                    Text("Day and time of leaving", comment: "Spoken for the button that opens the picker.")
                }
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.timeZone, zone)
                .environment(\.calendar, calendar)
            }
            .padding(20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(minWidth: 320, idealHeight: height)
        .tint(Color(palette.blue))
        .presentationCompactAdaptation(.sheet)
        .presentationDetents([.height(height), .large])
    }

    /// Every time of the drive is written in steps of five minutes, so none between them is chosen.
    private var date: Binding<Date> {
        Binding { leaving } set: { new in
            leave(min(choice.upperBound, max(choice.lowerBound, RoadTimes.roughly(new))))
        }
    }

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = zone
        return calendar
    }
}
