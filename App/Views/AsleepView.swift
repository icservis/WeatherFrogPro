import SwiftUI
import WeatherFrogKit

/// No forecast, and so no numbers: only what happened and a way to ask again.
struct AsleepView: View {
    let error: ForecastError
    let tryAgain: () -> Void

    var body: some View {
        VStack(spacing: 12) {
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
        .multilineTextAlignment(.center)
        .padding()
    }

    private var detail: String? {
        switch error {
        case .notPermitted(let detail), .unavailable(let detail): detail
        case .offline, .cancelled: nil
        }
    }
}
