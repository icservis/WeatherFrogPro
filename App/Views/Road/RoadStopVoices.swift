import SwiftUI
import WeatherFrogKit

/// What VoiceOver finds on the map: the stops in the order of the road, also those whose sign has no room. The map
/// itself would read them from north to south.
struct RoadStopVoices: View {
    let drive: RoadDrive
    let marks: RoadMarks
    /// Of what is seen of the map.
    let foot: CGFloat
    @Binding var asked: RoadStop.ID?

    @Environment(\.weatherFormat) private var format

    var body: some View {
        GeometryReader { space in
            let seen = CGRect(x: 0, y: 0, width: space.size.width, height: foot)
            ForEach(drive.stops) { stop in
                if let spot = marks.spots[stop.id], seen.contains(spot) {
                    let dot = CGRect(origin: spot, size: .zero).insetBy(dx: -RoadMarks.reach, dy: -RoadMarks.reach)
                    let frame = marks.signs[stop.id].map(dot.union) ?? dot
                    Color.clear
                        .frame(width: frame.width, height: frame.height)
                        .accessibilityElement()
                        .accessibilityLabel(Text(verbatim: name(stop)))
                        .accessibilityValue(Text(verbatim: RoadWords(stop, of: drive, format: format).spokenWeather))
                        .accessibilityAddTraits(stop.id == drive.read ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction { asked = stop.id }
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .allowsHitTesting(false)
    }

    private func name(_ stop: RoadDrive.Stop) -> String {
        "\(drive.name(of: stop.stop)), \(drive.trip.time(at: stop.stop, format))"
    }
}
