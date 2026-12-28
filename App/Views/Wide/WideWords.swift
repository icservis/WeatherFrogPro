import SwiftUI
import WeatherFrogKit

/// The words on the sky of a wide page: the place, the weather, and what comes, a line for each sentence.
struct WideWords: View {
    /// `nil` at the first start, which is about no place.
    let name: String?
    /// Said in the place of the weather while there is none.
    let saying: String?
    /// `nil` when there is no weather for now.
    let words: TodayWords?
    /// That the sun does not rise, and that the times are not those of the device.
    let notes: [String]
    /// Why there is no newer weather.
    let trouble: String?
    let width: CGFloat
    /// Where the lines stand, from the upper left corner of the words, and how high they are together.
    @Binding var lines: [CGRect]
    @Binding var height: CGFloat

    @State private var frames: [Line: CGRect] = [:]
    @Environment(\.weatherFade) private var fade
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What is said has a frame for each sentence, for while one gives way to the next.
    private enum Line: Hashable { case name, saying(String), note, condition, sentence(Int), trouble }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            if let saying {
                measured(.saying(saying), EvenLines {
                    Text(verbatim: saying).wideText(name == nil ? .title : .title2, weight: .semibold)
                })
                .accessibilityAddTraits(name == nil ? .isHeader : [])
                .padding(.top, name == nil ? 0 : 2)
                // Another sentence fades in, its letters do not move about.
                .id(saying)
                .transition(.opacity)
            }
            if let words {
                measured(.condition, Text(verbatim: words.condition).wideText(.title2)
                    .fadesOver(words.condition)
                    .reads(words.spokenCondition))
                    .padding(.top, 2)
                    // The name changes at once, and nothing of the place before may stand under it.
                    .transition(.numbers)
            }
            let sentences = sentences
            if words != nil || !sentences.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(sentences.indices, id: \.self) { index in
                        measured(.sentence(index), EvenLines {
                            Text(verbatim: sentences[index]).wideText(.body, weight: .medium)
                        }
                        .fadesOver(sentences[index])
                        .recolorsInPlace())
                        // One too many now fades as the others do.
                        .transition(.opacity)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityHidden(sentences.isEmpty)
                .padding(.top, sentences.isEmpty ? 0 : 8)
                // Those of another place are gone at once.
                .id(fade.place)
                .transition(.numbers)
            }
            if let trouble {
                measured(.trouble, Text(verbatim: trouble).wideText(.subheadline))
                    .padding(.top, 8)
                    .transition(.numbers)
            }
        }
        .transaction(value: words) { fade.carry(&$0, isStill: reduceMotion) }
        .recolors()
        .fixedSize(horizontal: false, vertical: true)
        .coordinateSpace(.named(WordsSpace()))
        .frame(width: width, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .onChange(of: shown, initial: true) { _, shown in lines = shown }
        // Beyond it the number would have no room.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// The note stands on the name's own line if it has room there.
    @ViewBuilder private var heading: some View {
        if let name {
            NotedName(spacing: 12) {
                title(name)
                if let note = words?.note { self.note(note) }
            }
            // Inside of that for the words, with which the note would go at once where they do not glide.
            .transaction(value: words) { fade.carry(&$0) }
            // A note that is still going goes with its place, or it would stand under the name of the next.
            .id(fade.place)
            .transition(.identity)
        }
    }

    private func title(_ name: String) -> some View {
        measured(.name, Text(verbatim: name).wideText(.title, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
            // On its own: it stays where it is, and with Reduce Motion the words around it do not glide.
            .recolors()
    }

    private func note(_ note: String) -> some View {
        measured(.note, Text(verbatim: note).wideText(.subheadline).fadesOver(note).reads(note)).fixedSize()
    }

    private var sentences: [String] {
        ((words?.sentences ?? []) + notes)
            // A time stays with the word before it: "from 12:00".
            .map { $0.replacing(/\ (?=\d)/, with: "\u{00A0}") }
    }

    /// Without the frames of lines that are gone.
    private var shown: [CGRect] {
        frames.filter { line, _ in
            switch line {
            case .name: name != nil
            case .saying(let sentence): sentence == saying
            case .note: words?.note != nil
            case .condition: words != nil
            case .sentence(let index): index < sentences.count
            case .trouble: trouble != nil
            }
        }
        .values.sorted { ($0.minY, $0.minX) < ($1.minY, $1.minX) }
    }

    private func measured(_ line: Line, _ text: some View) -> some View {
        text.onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named(WordsSpace()))
        } action: {
            frames[line] = $0
        }
    }
}

/// A text that needs several lines, in lines of about the same length and not with a single word on the last.
private struct EvenLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let size = text.sizeThatFits(proposal)
        guard let most = proposal.width, most.isFinite,
              size.height > text.sizeThatFits(.unspecified).height + 1 else { return size }
        // The narrowest that takes no more lines. Under half of the room it always would.
        var (least, width) = (most / 2, most)
        while width - least > 1 {
            let middle = (least + width) / 2
            let height = text.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height
            if height > size.height + 1 { least = middle } else { width = middle }
        }
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct WordsSpace: Hashable {}
