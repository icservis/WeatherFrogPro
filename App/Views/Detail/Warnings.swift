import SwiftUI
import WeatherFrogKit

/// Official warnings. Their text is shown as it came, with the agency and the link.
struct WarningList: View {
    let report: WarningReport?

    var body: some View {
        if let warnings = report?.warnings, !warnings.isEmpty {
            VStack(spacing: 8) {
                ForEach(warnings) { warning in
                    WarningCard(warning: warning)
                }
            }
        }
    }
}

/// One quiet line for when there is no warning to show, so that silence is not read as safety.
struct WarningNote: View {
    let report: WarningReport?
    let checkedAt: Date?
    let timeZone: TimeZone

    var body: some View {
        if let text {
            Text(text)
                .font(.footnote)
                .foregroundStyle(Color(.softText))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private var text: LocalizedStringResource? {
        guard let report else {
            // The warnings have expired, so only the time they were last received is left to say.
            guard let checkedAt else { return nil }
            let time = checkedAt.formatted(.inZone(timeZone).hour().minute())
            return LocalizedStringResource("Official warnings last checked at \(time)", comment: "The variable is a time of day.")
        }
        guard report.warnings.isEmpty else { return nil }
        return switch report.coverage {
        case .available: "No official warnings."
        case .temporarilyUnavailable: "Official warnings are temporarily unavailable."
        case .unsupported: "Official warnings are not available for this place."
        case .unknown: "It is not known whether there are official warnings."
        }
    }
}

private struct WarningCard: View {
    let warning: OfficialWarning

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color(.temperatureLine))
                .accessibilityLabel(Text("Official warning"))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: warning.summary)
                    .font(.headline)
                Group {
                    if let region = warning.region {
                        Text(verbatim: region)
                    }
                    Text(severity)
                    Text(verbatim: warning.agency)
                        .foregroundStyle(Color(.softText))
                    Link("Details of the warning", destination: warning.detailsURL)
                        .foregroundStyle(Color(.leafText))
                }
                .font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.card), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.temperatureLine), lineWidth: 1.5) }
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
