#if DEBUG
import SwiftUI
import WeatherFrogKit

/// Shown at the end of the weather only when started with `-showDataCheck YES`.
struct DataCheckIfAsked: View {
    let forecast: Forecast
    let timeZone: TimeZone

    var body: some View {
        if UserDefaults.standard.bool(forKey: "showDataCheck") {
            DataCheckSection(forecast: forecast, timeZone: timeZone)
        }
    }
}

/// What the service actually sent. Finding this out is the purpose of this build.
struct DataCheckSection: View {
    let forecast: Forecast
    let timeZone: TimeZone

    var body: some View {
        Card(title: "Data check") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Hours received: \(forecast.hours?.value.count ?? 0)", comment: "Developer data. The variable is a count.")
                Text("Days received: \(forecast.days?.value.count ?? 0)", comment: "Developer data. The variable is a count.")
                Text("First hour: \(time(forecast.hours?.value.first?.date))", comment: "Developer data. The variable is a date and time.")
                Text("Fetched: \(time(forecast.fetchedAt))", comment: "Developer data. The variable is a date and time.")
                Text("Current expires: \(time(forecast.current?.expires))", comment: "Developer data. The variable is a date and time.")
                Text("Hours expire: \(time(forecast.hours?.expires))", comment: "Developer data. The variable is a date and time.")
                Text("Days expire: \(time(forecast.days?.expires))", comment: "Developer data. The variable is a date and time.")
                Text("Warnings expire: \(time(forecast.warnings?.expires))", comment: "Developer data. The variable is a date and time.")
                Text("Warning coverage: \(forecast.warnings?.value.coverage.rawValue ?? missing)", comment: "Developer data. The variable is a technical term.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
        }
    }

    private var missing: String { String(localized: "none") }

    private func time(_ date: Date?) -> String {
        date?.formatted(.inZone(timeZone).day().month().hour().minute(.twoDigits).second(.twoDigits).timeZone()) ?? missing
    }
}
#endif
