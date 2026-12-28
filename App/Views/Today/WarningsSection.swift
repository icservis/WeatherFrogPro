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
    /// They have run out, and new ones may be on their way.
    var isRenewing = false
    /// The page with every warning lies over this one, see `WarningsOverPage`.
    @Binding var showsAll: Bool

    /// What they took of the page. It is kept for the new ones, or everything below would jump up and down again.
    @State private var room: CGFloat = 0

    var body: some View {
        if isRenewing {
            Text("Loading the weather…")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(WarningColor.ink))
                .padding(.horizontal, 20)
                .padding(.top, 35)
                .frame(maxWidth: .infinity, minHeight: room, alignment: .topLeading)
                .background {
                    WarningSheet(outline: palette.outline.map { _ in WarningColor.ink }, isDark: palette.isDark)
                }
        } else if let warnings = forecast.warnings?.value.warnings, !warnings.isEmpty {
            WarningStack(warnings: warnings.bySeverity, palette: palette) { showsAll = true }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
        } else {
            NoWarnings(
                report: forecast.warnings?.value, checkedAt: checkedAt, timeZone: timeZone, palette: palette)
        }
    }
}

/// Their own colours, the same by day and night.
enum WarningColor {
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
                .background {
                    // The line for more contrast in ink, by night too: white is weak on orange.
                    WarningSheet(outline: palette.outline.map { _ in WarningColor.ink }, isDark: palette.isDark)
                }
            }
        }
        .foregroundStyle(Color(WarningColor.ink))
    }
}

/// One orange sheet, lit along its upper edge.
struct WarningSheet: View {
    let outline: LinearColor?
    let isDark: Bool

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
                        shape.stroke(.white.opacity(isDark ? 0.22 : 0.6), lineWidth: 5).blur(radius: 3)
                        shape.stroke(.white.opacity(isDark ? 0.34 : 0.85), lineWidth: 2)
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
struct WarningTitle: View {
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

    /// Of the link.
    @ScaledMetric(relativeTo: .subheadline) private var line = 18
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // What a finger gets over and under the words of the link.
        let air = max(0, (44 - line) / 2)
        VStack(alignment: .leading, spacing: 0) {
            Button(action: showAll) {
                VStack(alignment: .leading, spacing: 0) {
                    WarningTitle(summary: warning.summary, symbol: .body.bold(), spacing: 11)
                        .font(.title3.bold())
                        .tracking(-0.4)
                        .lineSpacing(2)
                        .wholeLines()
                        .padding(.vertical, 1.2)
                    SmallLines {
                        Group {
                            if isLarge {
                                if let region = warning.region { Text(verbatim: region) }
                                Text(verbatim: warning.severityText)
                            } else {
                                Text(verbatim: warning.placeAndSeverity)
                            }
                            Text(verbatim: warning.agency)
                        }
                        .wholeLines()
                    }
                    .font(.subheadline.weight(.medium))
                    .tracking(-0.25)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            WarningLink(warning: warning, drop: isLarge ? 0 : 1)
                .font(.subheadline.weight(.medium))
                // As high as a finger needs, without moving the lines apart, down to the edge of the next sheet,
                // which would take the rest. The largest text is as high itself.
                .padding(.top, isLarge ? 0 : -air)
                .padding(.bottom, isLarge ? 0 : 2 - air)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
        .padding(.top, 35)
        .padding(.bottom, 11)
    }

    private var isLarge: Bool { typeSize.isAccessibilitySize }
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
                        .lineSpacing(1.7)
                        .wholeLines()
                        .padding(.vertical, 0.85)
                        .accessibilityLabel(Text("Official warning") + Text(verbatim: ", \(warning.summary)"))
                    SmallLines {
                        Group {
                            if typeSize.isAccessibilitySize {
                                Text(verbatim: warning.severityText)
                                Text(verbatim: warning.agency)
                            } else {
                                Text(verbatim: "\(warning.severityText). \(warning.agency)")
                            }
                        }
                        .wholeLines()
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
                    .font(.subheadline.weight(.semibold))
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

extension View {
    /// Each text takes the lines it needs. A stack that knows its height offers its texts equal shares of it, and
    /// one that needs a little more than its share would be cut although there is room.
    func wholeLines() -> some View { fixedSize(horizontal: false, vertical: true) }
}

struct WarningLink: View {
    let warning: OfficialWarning
    var hasArrow = false
    /// How far the words stand under the middle of what a finger gets.
    var drop: CGFloat = 0

    var body: some View {
        Link(destination: warning.detailsURL) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Details of the warning")
                    .underline()
                if hasArrow {
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.weight(.medium))
                        .imageScale(.small)
                        .offset(y: -1.5)
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, drop * 2)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        // Not the accent colour, which cannot be read on orange.
        .buttonStyle(.plain)
    }
}

/// So that silence is not read as safety.
private struct NoWarnings: View {
    let report: WarningReport?
    let checkedAt: Date?
    let timeZone: TimeZone
    let palette: Palette

    var body: some View {
        let note = NoWarningWords(report: report, checkedAt: checkedAt, timeZone: timeZone)
        if !note.isEmpty {
            SmallLines {
                if let none = note.none {
                    Text(verbatim: none)
                        .font(.headline)
                        .tracking(-0.34)
                        .foregroundStyle(Color(palette.ink))
                }
                if let rest = note.rest { Text(verbatim: rest) }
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
}

extension OfficialWarning {
    /// The words about how severe it is are ours, the grade is as delivered.
    var severityText: String {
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
