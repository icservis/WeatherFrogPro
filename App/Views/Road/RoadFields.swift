import SwiftUI

/// The two rows for the ends of the road. A tap turns a row into a field.
struct RoadFields: View {
    let from, to: RoadEnd?
    let palette: Palette
    @Binding var typing: RoadPageState.End?
    @Binding var words: String
    /// The window is as low as that of a phone on its side.
    var isLow = false
    /// Return.
    var submit: () -> Void = {}

    @FocusState private var focused: RoadPageState.End?
    @AccessibilityFocusState private var spoken: RoadPageState.End?
    /// What stood in the field when it was opened.
    @State private var before: RoadEnd?
    /// The row that VoiceOver goes to once the sheet stands.
    @State private var next: RoadPageState.End?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.self) { end in
                if end != rows.first {
                    Rectangle()
                        .fill(Color(palette.ink2).opacity(0.25))
                        .frame(height: 1)
                        .padding(.leading, 44)
                }
                if typing == end { field(end) } else { row(end) }
            }
        }
        .modifier(Well(corner: 22, palette: palette))
        .onChange(of: typing, initial: true) { old, new in
            if let new {
                (before, next) = (new == .from ? from : to, nil)
            } else if let old {
                next = RoadPageState.row(after: old, was: before, from: from, to: to)
            }
        }
        .task(id: next) {
            guard let next else { return }
            try? await Task.sleep(for: RoadSpoken.rest)
            if !Task.isCancelled { spoken = next }
        }
    }

    /// In the largest text and in a low window the keyboard leaves no room for both of them and a town.
    private var rows: [RoadPageState.End] {
        if typeSize.isAccessibilitySize || isLow, let typing { [typing] } else { RoadPageState.End.allCases }
    }

    private func row(_ end: RoadPageState.End) -> some View {
        let chosen = end == .from ? from : to
        return Button { typing = end } label: {
            RoadFieldLine(end: end, symbol: symbol(end, chosen), palette: palette) {
                Group {
                    if let chosen { Text(verbatim: chosen.name) } else { question(end) }
                }
                .fontWeight(chosen == nil ? .regular : .medium)
                .foregroundStyle(Color(chosen == nil ? palette.ink2 : palette.ink))
                .multilineTextAlignment(.leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(FadingButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(end.title)
        .accessibilityValue(chosen.map { Text(verbatim: $0.name) } ?? question(end))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { typing = end }
        .accessibilityFocused($spoken, equals: end)
    }

    private func field(_ end: RoadPageState.End) -> some View {
        // What is chosen stays so until another place is, and can be read meanwhile.
        let prompt = (end == .from ? from : to).map { Text(verbatim: $0.name) } ?? question(end)
        return RoadFieldLine(end: end, symbol: "magnifyingglass", palette: palette) {
            HStack(spacing: 0) {
                TextField(text: $words, prompt: prompt.foregroundStyle(Color(palette.ink2))) { end.title }
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.leading)
                    .autocorrectionDisabled()
                    .accessibilityLabel(end.title)
                    .foregroundStyle(Color(palette.ink))
                    .focused($focused, equals: end)
                    .submitLabel(.search)
                    .onSubmit(submit)
                    .onAppear { focused = end }
                if !words.isEmpty { clear(end) }
            }
        }
    }

    private func clear(_ end: RoadPageState.End) -> some View {
        Button {
            words = ""
            focused = end
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 17))
                .foregroundStyle(Color(palette.ink2))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(FadingButtonStyle())
        // Past the air of the line, so that the cross stands as far from the side as from above.
        .padding(.trailing, -24)
        .accessibilityLabel(Text("Clear the text", comment: "Spoken for the cross in a text field that empties it."))
    }

    private func question(_ end: RoadPageState.End) -> Text {
        switch end {
        case .from: Text("Where do you start?", comment: "In the empty field for the start of a drive.")
        case .to: Text("Where are you going?", comment: "In the empty field for the destination of a drive.")
        }
    }

    private func symbol(_ end: RoadPageState.End, _ chosen: RoadEnd?) -> String {
        switch chosen {
        case .here: "location.fill"
        case .place: "mappin"
        case nil: "magnifyingglass"
        }
    }
}

extension RoadPageState.End {
    fileprivate var title: Text {
        switch self {
        case .from: Text("From", comment: "Before the place where a drive starts.")
        case .to: Text("To", comment: "Before the place where a drive ends.")
        }
    }
}

/// The symbol, the name of the field, and what stands in it.
private struct RoadFieldLine<Value: View>: View {
    let end: RoadPageState.End
    let symbol: String
    let palette: Palette
    @ViewBuilder let value: Value

    @ScaledMetric(relativeTo: .body) private var sign = 16
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // In the largest text a name beside them would break at every letter.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: min(sign, 28), weight: .semibold))
                .foregroundStyle(Color(palette.blue))
                .frame(width: 22)
                .accessibilityHidden(true)
            layout {
                title
                value
            }
            Spacer(minLength: 0)
        }
        .roadFont(.body)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .frame(minHeight: 52)
    }

    /// Both are as wide as the wider one, so that what stands beside them begins at one line.
    private var title: some View {
        ZStack(alignment: .leading) {
            ForEach(RoadPageState.End.allCases, id: \.self) { $0.title.hidden() }
            end.title
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(Color(palette.ink2))
        .frame(minWidth: 46, alignment: .leading)
        .accessibilityHidden(true)
    }
}
