import SwiftUI
import WeatherFrogKit

/// No forecast, and so no numbers: only what happened and a way to ask again.
struct AsleepView: View {
    let error: ForecastError
    let tryAgain: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(message)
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

    private var message: LocalizedStringResource {
        switch error {
        case .offline: "You are offline, so there is no weather to show."
        case .notPermitted: "WeatherKit could not sign this app in. Either the connection is poor, or WeatherKit is not switched on for the app."
        case .cancelled, .unavailable: "The weather is unavailable right now."
        }
    }

    private var detail: String? {
        switch error {
        case .notPermitted(let detail), .unavailable(let detail): detail
        case .offline, .cancelled: nil
        }
    }
}
