import SwiftUI
import WeatherFrogKit

/// Official warnings, each on a sheet of its own that lies on the forecast, or one quiet line that says
/// why there is none.
///
/// The last sheet is 40 pt longer than its words, for the round corners of the paper laid over its foot.
struct WarningsSection: View {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let palette: Palette
    let format: WeatherFormat
    /// When warnings were last received.
    let checkedAt: Date?
    /// The page with every warning lies over this one.
    @Binding var showsAll: Bool

    var body: some View {
        if let warnings = forecast.warnings?.value.warnings, !warnings.isEmpty {
            WarningStack(warnings: warnings, palette: palette) { showsAll = true }
                .sheet(isPresented: $showsAll) { WarningPage(warnings: warnings, outline: palette.outline) }
        } else {
            NoWarnings(
                report: forecast.warnings?.value, checkedAt: checkedAt, timeZone: timeZone, palette: palette)
        }
    }
}

/// Their own colours, the same by day and night.
private enum WarningColor {
    static let paper = LinearColor(hex: 0xffa51f)
    static let ink = LinearColor(hex: 0x231300)
}

private struct WarningStack: View {
    let warnings: [OfficialWarning]
    let palette: Palette
    let showAll: () -> Void

    var body: some View {
        VStack(spacing: -Stage.corner) {
            ForEach(Array(warnings.enumerated()), id: \.element.id) { index, warning in
                Group {
                    if index == 0 {
                        FirstWarning(warning: warning, showAll: showAll)
                    } else {
                        NextWarning(warning: warning, showAll: showAll)
                    }
                }
                .padding(.bottom, Stage.corner)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { WarningSheet(outline: palette.outline) }
            }
        }
        .foregroundStyle(Color(WarningColor.ink))
    }
}

/// One orange sheet, lit along its upper edge.
private struct WarningSheet: View {
    let outline: LinearColor?

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        shape
            .fill(Color(WarningColor.paper))
            .overlay {
                // The light of the forecast's own sheet, or its line for more contrast.
                if let outline {
                    shape.stroke(Color(outline), lineWidth: 3)
                } else {
                    ZStack {
                        shape.stroke(.white.opacity(0.6), lineWidth: 5).blur(radius: 3)
                        shape.stroke(.white.opacity(0.85), lineWidth: 2)
                    }
                    .mask(alignment: .top) {
                        LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 44)
                    }
                }
            }
            .clipShape(shape)
    }
}

/// The sign beside the title, or over it for the largest text.
private struct WarningTitle: View {
    let summary: String
    let symbol: Font
    let spacing: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: spacing))
        layout {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(symbol)
                .accessibilityLabel(Text("Official warning"))
            Text(verbatim: summary)
        }
    }
}

private struct FirstWarning: View {
    let warning: OfficialWarning
    let showAll: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: showAll) {
                VStack(alignment: .leading, spacing: 0) {
                    WarningTitle(summary: warning.summary, symbol: .body.bold(), spacing: 11)
                        .font(.title3.bold())
                        .tracking(-0.4)
                    SmallLines {
                        if typeSize.isAccessibilitySize {
                            if let region = warning.region { Text(verbatim: region) }
                            Text(verbatim: warning.severityText)
                        } else {
                            Text(verbatim: warning.placeAndSeverity)
                        }
                        Text(verbatim: warning.agency)
                    }
                    .font(.subheadline.weight(.medium))
                    .tracking(-0.25)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            WarningLink(warning: warning)
                .font(.subheadline.weight(.medium))
                // As high as a finger needs, without moving the lines apart. The largest text is as high itself.
                .padding(.vertical, typeSize.isAccessibilitySize ? 0 : -12)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
        .padding(.top, 35)
        .padding(.bottom, 11)
    }
}

/// The ones below the first are shorter; a tap shows them in full.
private struct NextWarning: View {
    let warning: OfficialWarning
    let showAll: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Button(action: showAll) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: warning.summary)
                        .font(.headline)
                        .tracking(-0.25)
                        .accessibilityLabel(Text("Official warning") + Text(verbatim: ", \(warning.summary)"))
                    SmallLines {
                        if typeSize.isAccessibilitySize {
                            Text(verbatim: warning.severityText)
                            Text(verbatim: warning.agency)
                        } else {
                            Text(verbatim: "\(warning.severityText). \(warning.agency)")
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .tracking(-0.25)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            Link(destination: warning.detailsURL) {
                Image(systemName: "arrow.up.right")
                    .font(.body.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .padding(.top, -4)
            .accessibilityLabel(Text("Details of the warning") + Text(verbatim: ": \(warning.summary)"))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 20)
        .padding(.trailing, 12)
        .padding(.top, 15)
        .padding(.bottom, 15)
    }
}

private struct WarningLink: View {
    let warning: OfficialWarning
    var hasArrow = false

    var body: some View {
        Link(destination: warning.detailsURL) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Details of the warning")
                    .underline()
                if hasArrow {
                    Image(systemName: "arrow.up.right")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        // Not the accent colour, which cannot be read on orange.
        .buttonStyle(.plain)
    }
}

/// Every warning with all its words.
private struct WarningPage: View {
    let warnings: [OfficialWarning]
    let outline: LinearColor?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: -Stage.corner) {
                ForEach(Array(warnings.enumerated()), id: \.element.id) { index, warning in
                    FullWarning(warning: warning)
                        .padding(.leading, 20)
                        // Room for the button that closes the page.
                        .padding(.trailing, 76)
                        .padding(.top, index == 0 ? 38 : 26)
                        .padding(.bottom, Stage.corner + 20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background { if index > 0 { WarningSheet(outline: outline) } }
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.4), in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text("Done"))
            .padding(.top, 33)
            .padding(.trailing, 16)
        }
        .foregroundStyle(Color(WarningColor.ink))
        .background(Color(WarningColor.paper))
        .presentationBackground(Color(WarningColor.paper))
        .presentationCornerRadius(Stage.corner)
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #else
        .frame(minWidth: 340, idealWidth: 420, minHeight: 320, idealHeight: 440)
        #endif
    }
}

private struct FullWarning: View {
    let warning: OfficialWarning

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            WarningTitle(summary: warning.summary, symbol: .title3.bold(), spacing: 10)
                .font(.title.bold())
                .tracking(-0.7)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            if let region = warning.region { Text(verbatim: region) }
            Text(verbatim: warning.severityText)
            Text(verbatim: warning.agency)
            WarningLink(warning: warning, hasArrow: true)
                .fontWeight(.semibold)
        }
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// So that silence is not read as safety.
private struct NoWarnings: View {
    let report: WarningReport?
    let checkedAt: Date?
    let timeZone: TimeZone
    let palette: Palette

    var body: some View {
        if report != nil || checkedAt != nil {
            SmallLines {
                switch report?.coverage {
                case .available:
                    Text("No official warnings.")
                        .font(.headline)
                        .tracking(-0.34)
                        .foregroundStyle(Color(palette.ink))
                    lastCheck
                case .temporarilyUnavailable: Text("Official warnings are temporarily unavailable.")
                case .unsupported: Text("Official warnings are not available for this place.")
                case .unknown: Text("It is not known whether there are official warnings.")
                // They have expired, so only the time they were last received is left to say.
                case nil: lastCheck
                }
            }
            .font(.subheadline)
            .tracking(-0.25)
            .foregroundStyle(Color(palette.ink2))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var lastCheck: some View {
        if let checkedAt {
            Text(
                "Official warnings last checked at \(checkedAt.formatted(.inZone(timeZone).hour().minute()))",
                comment: "The variable is a time of day.")
        }
    }
}

extension OfficialWarning {
    /// The words about how severe it is are ours, the grade is as delivered.
    fileprivate var severityText: String {
        switch severity {
        case .minor: String(localized: "Severity: minor")
        case .moderate: String(localized: "Severity: moderate")
        case .severe: String(localized: "Severity: severe")
        case .extreme: String(localized: "Severity: extreme")
        case .unknown: String(localized: "Severity: unknown")
        }
    }

    fileprivate var placeAndSeverity: String {
        region.map { "\($0). \(severityText)" } ?? severityText
    }
}
