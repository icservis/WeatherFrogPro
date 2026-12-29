import SwiftUI
import WeatherFrogKit

/// When one leaves and when one arrives, and the slider under it.
struct RoadLeave: View {
    let drive: RoadDrive
    let now: Date
    let palette: Palette
    let leave: (Date) -> Void

    @State private var isPicking = false
    @Environment(\.weatherFormat) private var format

    var body: some View {
        let times = RoadTimes(drive, now: now, format: format)
        VStack(spacing: 9) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { leaving(times) }
                    Spacer(minLength: 12)
                    arriving(times)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { leaving(times) }
                    arriving(times)
                }
                VStack(alignment: .leading, spacing: 6) {
                    leaving(times)
                    arriving(times)
                }
            }
            .roadFont(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Not on the time, which may go over to two lines while one chooses.
            .popover(isPresented: $isPicking, attachmentAnchor: .point(UnitPoint(x: 0.3, y: 0.5))) {
                RoadPicker(
                    leaving: drive.trip.leaving, choice: drive.leaving, zone: drive.from.timeZone, palette: palette,
                    leave: leave)
            }
            RoadSlider(
                leaving: drive.trip.leaving, choice: drive.leaving, zone: drive.from.timeZone, spoken: times.leaving,
                palette: palette, leave: leave)
        }
    }

    @ViewBuilder private func leaving(_ times: RoadTimes) -> some View {
        Text("Leave", comment: "On a drive, before the time at which one leaves.")
            .foregroundStyle(Color(palette.ink2))
            .accessibilityHidden(true)
        Button { isPicking = true } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: times.leaving).fontWeight(.semibold)
                Image(systemName: "chevron.up.chevron.down")
                    .roadFont(.footnote, .semibold)
                    .foregroundStyle(Color(palette.ink2))
            }
            .wideTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Day and time of leaving", comment: "Spoken for the button that opens the picker."))
        .accessibilityValue(Text(verbatim: times.leaving))
    }

    private func arriving(_ times: RoadTimes) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Arrive", comment: "On a drive, before the time at which one arrives.")
                .foregroundStyle(Color(palette.ink2))
            Text(verbatim: times.arriving).fontWeight(.semibold)
        }
        .accessibilityElement(children: .combine)
    }
}
