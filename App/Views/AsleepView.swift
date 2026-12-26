import SwiftUI
import WeatherFrogKit

/// No forecast, and so no numbers: only what happened and a way to ask again.
struct AsleepView: View {
    let error: ForecastError
    var alignment = HorizontalAlignment.center
    let tryAgain: () -> Void

    var body: some View {
        VStack(alignment: alignment, spacing: 12) {
            Text(error.sentence)
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
            Button("Try again", action: tryAgain)
                .buttonStyle(.bordered)
            if let detail {
                Text(verbatim: detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .multilineTextAlignment(alignment == .leading ? .leading : .center)
        .padding(alignment == .leading ? .vertical : .all)
    }

    private var detail: String? {
        switch error {
        case .notPermitted(let detail), .unavailable(let detail): detail
        case .offline, .cancelled: nil
        }
    }
}
