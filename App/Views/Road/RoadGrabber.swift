import SwiftUI

/// The short line at the edge of the sheet. A tap on it does what pulling does.
struct RoadGrabber: View {
    let isUp: Bool
    let palette: Palette
    let toggle: () -> Void

    var body: some View {
        let line = RoadStage.grabber
        Button(action: toggle) {
            Capsule()
                .fill(Color(palette.ink2).opacity(palette.outline == nil ? 0.5 : 1))
                .frame(width: line.width, height: line.height)
                .padding(.leading, line.minX)
                .padding(.top, line.minY)
                .frame(width: line.maxX + line.minX, height: 44, alignment: .topLeading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isUp
                ? Text("Hide the drive", comment: "Spoken for the button that puts the line of a drive away.")
                : Text("Show the drive", comment: "Spoken for the button that brings the line of a drive."))
    }
}
