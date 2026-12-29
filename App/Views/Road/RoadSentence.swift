import SwiftUI
import WeatherFrogKit

/// The weather of the whole drive in one sentence, and under it what is missing, with a way to ask again.
struct RoadSentence: View {
    let report: RoadReport
    let palette: Palette
    let askAgain: () -> Void

    @Environment(\.weatherFormat) private var format

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let summary = report.summary {
                sentence(Text(verbatim: summary.text(format)))
            } else if report.missing == nil {
                // Its line is kept, so that the sheet stands still when it comes.
                Text(verbatim: " ").roadFont(.body, .medium).accessibilityHidden(true)
            }
            if let missing = report.missing {
                switch missing {
                case .part: again(Text(missing.sentence).foregroundStyle(Color(palette.ink2)))
                case .all: again(Text(missing.sentence).fontWeight(.medium))
                case .tooFar: sentence(Text(missing.sentence))
                }
            }
        }
    }

    private func sentence(_ text: Text) -> some View {
        text.roadFont(.body, .medium).fixedSize(horizontal: false, vertical: true)
    }

    private func again(_ text: Text) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                text.roadFont(.body)
                button
            }
            VStack(alignment: .leading, spacing: 6) {
                text.roadFont(.body).fixedSize(horizontal: false, vertical: true)
                button
            }
        }
    }

    private var button: some View {
        Button(action: askAgain) {
            Text("Try again")
                .roadFont(.body, .semibold)
                .foregroundStyle(Color(palette.blue))
                .wideTarget()
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Room for a finger over and under a line of words, without moving what stands around it.
    func wideTarget() -> some View {
        padding(.vertical, 12)
            .contentShape(.rect)
            .padding(.vertical, -12)
    }
}
