import SwiftUI
import WeatherFrogKit

/// Official warnings. Their text is shown as it came, with the agency and the link.
struct WarningsSection: View {
    let report: WarningReport

    var body: some View {
        Card(title: "Official warnings") {
            if report.warnings.isEmpty {
                Text(emptyMessage)
            } else {
                ForEach(report.warnings) { warning in
                    WarningRow(warning: warning)
                }
            }
        }
    }

    private var emptyMessage: LocalizedStringResource {
        switch report.coverage {
        case .available: "No official warnings."
        case .temporarilyUnavailable: "Official warnings are temporarily unavailable."
        case .unsupported: "Official warnings are not available for this place."
        case .unknown: "It is not known whether there are official warnings."
        }
    }
}

private struct WarningRow: View {
    let warning: OfficialWarning

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(verbatim: warning.summary)
                    .font(.body.bold())
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            if let region = warning.region {
                Text(verbatim: region)
            }
            Text(severity)
            Text(verbatim: warning.agency)
                .foregroundStyle(.secondary)
            Link("Details of the warning", destination: warning.detailsURL)
                .foregroundStyle(Color(.leafText))
        }
    }

    private var severity: LocalizedStringResource {
        switch warning.severity {
        case .minor: "Severity: minor"
        case .moderate: "Severity: moderate"
        case .severe: "Severity: severe"
        case .extreme: "Severity: extreme"
        case .unknown: "Severity: unknown"
        }
    }
}
