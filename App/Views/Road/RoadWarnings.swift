import SwiftUI
import WeatherFrogKit

extension EnvironmentValues {
    /// Whether the official warnings of the drive lie over the sheet. The page keeps it.
    @Entry var showsRoadWarnings: Binding<Bool> = .constant(false)
}

/// One row for the official warnings on the way, which opens them. Nothing without any, not even air.
struct RoadWarnings: View {
    let warnings: [RoadWarning]
    /// They have run out, and new ones may be on their way.
    let isRenewing: Bool
    let stops: [RoadDrive.Stop]
    let palette: Palette

    /// It is kept for the new ones, or the sheet would go down and up again.
    @State private var height: CGFloat = 44
    @Environment(\.showsRoadWarnings) private var isShown

    var body: some View {
        if let first = warnings.first {
            Button { isShown.wrappedValue = true } label: {
                row(title(first), agency: warnings.count == 1 ? first.warning.agency : nil, least: 44, opens: true)
                    .contentShape(.rect(cornerRadius: 22))
            }
            .buttonStyle(FadingButtonStyle())
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .padding(.top, 10)
        } else if isRenewing {
            // Nothing that has run out can be opened.
            row(Text("Loading the weather…"), least: height, opens: false).padding(.top, 10)
        }
    }

    /// Apple wants the full name of the agency wherever the words of one warning stand.
    private func row(_ title: Text, agency: String? = nil, least: CGFloat, opens: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                title
                if let agency { Text(verbatim: agency).roadFont(.footnote) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if opens { Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true) }
        }
        .roadFont(.subheadline, .semibold)
        .foregroundStyle(Color(WarningColor.ink))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: least)
        .background(Color(WarningColor.paper), in: .rect(cornerRadius: 22))
        .overlay {
            if palette.outline != nil {
                RoundedRectangle(cornerRadius: 22).strokeBorder(Color(WarningColor.ink), lineWidth: 1.5)
            }
        }
        // As high as its lines, however little room the sheet has.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func title(_ first: RoadWarning) -> Text {
        warnings.count == 1
            ? Text(verbatim: first.warning.summary)
                .accessibilityLabel(Text("Official warning") + Text(verbatim: ", \(first.warning.summary)"))
            : Text(
                "\(warnings.count) official warnings on the way",
                comment: "A button on the page about a drive that opens all of them.")
    }
}
