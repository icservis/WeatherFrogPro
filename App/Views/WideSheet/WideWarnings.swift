import SwiftUI
import WeatherFrogKit

/// Official warnings beside each other, all their words in sight. The paper of the forecast lies over their foot.
struct WideWarnings: View {
    /// None while they are asked for anew.
    let warnings: [OfficialWarning]
    let columns: WarningColumns
    /// The sheet goes on under the system's bar at the side of an iPhone Duo.
    let width: CGFloat
    let type: WideType
    let palette: Palette

    var body: some View {
        Grid(
            alignment: .topLeading, horizontalSpacing: WarningColumns.gap.width,
            verticalSpacing: WarningColumns.gap.height
        ) {
            if warnings.isEmpty {
                Text("Loading the weather…").font(WarningColumns.rest(type).font)
            }
            ForEach(Array(stride(from: 0, to: warnings.count, by: columns.count)), id: \.self) { start in
                GridRow {
                    ForEach(start..<min(start + columns.count, warnings.count), id: \.self) { index in
                        WideWarning(warning: warnings[index], isFirst: index == 0, type: type)
                            .frame(width: columns.column, alignment: .leading)
                    }
                }
            }
        }
        .padding(.top, columns.top)
        .padding(.horizontal, columns.side)
        .frame(width: width, height: columns.height, alignment: .topLeading)
        // The line for more contrast in ink, by night too: white is weak on orange.
        .background {
            WarningSheet(outline: palette.outline.map { _ in WarningColor.ink }, isDark: palette.isDark)
        }
        .foregroundStyle(Color(WarningColor.ink))
    }
}

private struct WideWarning: View {
    let warning: OfficialWarning
    let isFirst: Bool
    let type: WideType

    var body: some View {
        let title = WarningColumns.title(isFirst: isFirst, type)
        let sign = WarningColumns.sign(isFirst: isFirst, type)
        let rest = WarningColumns.rest(type)
        VStack(alignment: .leading, spacing: WarningColumns.titleAir) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: sign.size, weight: isFirst ? .bold : .semibold))
                    .frame(width: sign.width, alignment: .leading)
                    .accessibilityLabel(Text("Official warning"))
                Text(verbatim: warning.summary)
                    .font(title.font)
                    .tracking(title.tracking)
                    .modifier(LineHeight(style: title))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            FlowLayout(gap: WarningColumns.wordGap) {
                ForEach([warning.region, warning.severityText, warning.agency].compactMap(\.self), id: \.self) {
                    Text(verbatim: $0)
                        .modifier(LineHeight(style: rest))
                }
                Link(destination: warning.detailsURL) {
                    Text("Details of the warning")
                        .fontWeight(.semibold)
                        .underline()
                        .modifier(LineHeight(style: rest))
                        // As high as a finger needs, without moving the lines apart.
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                        .padding(.vertical, -12)
                }
                // Not the accent colour, which cannot be read on orange.
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Details of the warning") + Text(verbatim: ": \(warning.summary)"))
            }
            .font(rest.font)
            .tracking(rest.tracking)
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.leading)
    }
}

extension WarningColumns {
    /// - Parameter hands: see `WideSheet`.
    init(
        _ warnings: [OfficialWarning], stage: WideStage, hands: ClosedRange<CGFloat>?, hasLabel: Bool, type: WideType
    ) {
        let link = String(localized: "Details of the warning")
        self.init(
            warnings.map { warning in
                Words(
                    title: warning.summary,
                    rest: [warning.region, warning.severityText, warning.agency, link].compactMap(\.self))
            },
            page: stage.page, margin: stage.margin, isNarrow: stage.isNarrow,
            // Where he may stand at most, as long as nobody says it better.
            hands: hands ?? (0.4 * stage.page)...stage.page, hasLabel: hasLabel, type: type)
    }
}
