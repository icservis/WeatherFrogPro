import SwiftUI
import WeatherFrogKit

/// The four choices of units. Each tile shows the weather of the place in its unit, so that a choice is seen
/// before it is made.
struct UnitTiles: View {
    /// `nil` without weather. Then the tiles have only names.
    let sample: UnitSample?
    let palette: Palette
    /// On the Mac's window a quantity is one row, on a sheet its tiles stand under its name.
    var isPanel = false

    @AppStorage(UnitKey.temperature, store: SharedGroup.defaults) private var temperature = TemperatureChoice.automatic
    @AppStorage(UnitKey.wind, store: SharedGroup.defaults) private var wind = WindChoice.automatic
    @AppStorage(UnitKey.rain, store: SharedGroup.defaults) private var rain = RainChoice.automatic
    @AppStorage(UnitKey.pressure, store: SharedGroup.defaults) private var pressure = PressureChoice.automatic
    /// How wide the words of the automatic tiles are, in the order of the quantities.
    @State private var words = [CGFloat](repeating: 0, count: 4)
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if isPanel {
            groups(.panel)
        } else if typeSize.isAccessibilitySize {
            groups(.lines)
        } else {
            // All groups in the same columns, as many as the longest words leave.
            ViewThatFits(in: .horizontal) {
                if sample != nil {
                    groups(.columns(3))
                    // Rather than two columns, for "30.09 inHg" on a phone.
                    groups(.columns(3, isTight: true))
                }
                groups(.columns(2))
                groups(.lines)
            }
        }
    }

    private func groups(_ shape: TileShape) -> some View {
        let columns = PanelColumns(hasNumbers: sample != nil, words: words.max() ?? 0)
        return VStack(alignment: .leading, spacing: shape == .panel ? 8 : 26) {
            UnitGroup(
                title: Text("Temperature"), tiles: UnitTile.all(sample, locale: locale), choice: $temperature,
                shape: shape, palette: palette, columns: columns, words: $words[0])
            UnitGroup(
                title: Text("Wind"), tiles: UnitTile.all(sample, locale: locale), choice: $wind, shape: shape,
                palette: palette, columns: columns, words: $words[1])
            UnitGroup(
                title: Text(
                    "settings.rain", comment: "Setting: the unit in which rain and snow amounts are shown."),
                tiles: UnitTile.all(sample, locale: locale), choice: $rain, shape: shape, palette: palette,
                columns: columns, words: $words[2])
            UnitGroup(
                title: Text("Pressure"), tiles: UnitTile.all(sample, locale: locale), choice: $pressure,
                shape: shape, palette: palette, columns: columns, words: $words[3])
        }
    }
}

private enum TileShape: Hashable {
    /// With smaller numbers when they are tight.
    case columns(Int, isTight: Bool = false)
    /// Under each other, for the largest text.
    case lines
    /// One row beside its name.
    case panel
}

/// One quantity in all its units.
private struct UnitGroup<Choice: UnitChoice>: View {
    let title: Text
    let tiles: [UnitTile<Choice>]
    @Binding var choice: Choice
    let shape: TileShape
    let palette: Palette
    let columns: PanelColumns
    @Binding var words: CGFloat

    /// The words in the tiles stand under the name of the group, so the tiles reach out to the left.
    private static var inset: CGFloat { 14 }

    var body: some View {
        Group {
            switch shape {
            case .columns(let count, _):
                under { TileRows(columns: count) { buttons } }
            case .lines:
                under { VStack(alignment: .leading, spacing: 4) { buttons } }
            case .panel:
                #if os(macOS)
                HStack(spacing: PanelColumns.spacing) {
                    title
                        .sheetText(.body, .medium)
                        .foregroundStyle(Color(palette.ink2))
                        .accessibilityAddTraits(.isHeader)
                        .frame(width: columns.label, alignment: .leading)
                    ArrowKeys(tiles: tiles.map(\.choice), choice: $choice) { buttons }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                #endif
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func under(@ViewBuilder _ tiles: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GroupTitle(text: title, palette: palette)
            tiles().padding(.horizontal, -Self.inset)
        }
    }

    private var buttons: some View {
        ForEach(tiles) { tile in
            let isChosen = tile.choice == choice
            Button { choice = tile.choice } label: {
                TileLabel(
                    tile: tile, shape: shape, isChosen: isChosen, palette: palette, columns: columns, words: $words)
            }
            .buttonStyle(TileButtonStyle())
            .accessibilityLabel(tile.spoken)
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
    }
}

extension UnitTile {
    fileprivate var isAutomatic: Bool { choice == .automatic }

    /// The line under the number, or alone in the tile.
    fileprivate var title: Text {
        if !isAutomatic {
            Text(verbatim: unit)
        } else if words != nil {
            Text("Automatic", comment: "A choice of unit, under a value in the unit it means now.")
        } else {
            Text(
                "Automatic (\(unit))", comment: "A choice of unit. The variable is the unit it means now, such as m/s.")
        }
    }

    fileprivate var spoken: Text {
        guard let words else { return title }
        guard isAutomatic else { return Text(verbatim: words.spoken) }
        let automatic = String(
            localized: "Automatic", comment: "A choice of unit, under a value in the unit it means now.")
        return Text(verbatim: "\(automatic), \(words.spoken)")
    }
}

private struct TileLabel<Choice: UnitChoice>: View {
    let tile: UnitTile<Choice>
    let shape: TileShape
    let isChosen: Bool
    let palette: Palette
    let columns: PanelColumns
    @Binding var words: CGFloat

    var body: some View {
        content
            .foregroundStyle(Color(isChosen ? palette.ink : palette.ink2))
            .background {
                if isChosen { Color.clear.modifier(Well(corner: corner, palette: palette)) }
            }
            .contentShape(.rect(cornerRadius: corner))
            // A long name with its mark reaches into the gap before the next tile.
            .frame(width: shape == .panel ? width : nil, alignment: .leading)
    }

    /// In the Mac's window.
    private var width: CGFloat { tile.isAutomatic ? columns.automatic : columns.unit }

    private var hasNumber: Bool { tile.words != nil }

    private var corner: CGFloat {
        switch shape {
        case .panel: hasNumber ? 24 : 22
        case .columns: hasNumber ? 28 : 26
        case .lines: 28
        }
    }

    @ViewBuilder private var content: some View {
        switch shape {
        case .columns where hasNumber:
            VStack(alignment: .leading, spacing: 0) {
                number.frame(minHeight: 36)
                name
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .padding(.bottom, 13)
            .padding(.top, 19)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .overlay(alignment: .topTrailing) { check.padding(.top, 12).padding(.trailing, 14) }
        case .columns:
            HStack(spacing: 6) {
                name
                Spacer(minLength: 0)
                check
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: .infinity)
        case .lines:
            HStack(spacing: 12) {
                line
                Spacer(minLength: 0)
                check
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
        case .panel where hasNumber:
            VStack(alignment: .leading, spacing: 0) {
                number.fixedSize().modifier(measured).frame(height: 26)
                name
            }
            .padding(.leading, PanelColumns.inset)
            .frame(width: width, height: 60, alignment: .leading)
            // A narrow tile has no room for it beside a long number, only beside the name.
            .overlay(alignment: tile.isAutomatic ? .topTrailing : .bottomTrailing) {
                check
                    .padding(.vertical, tile.isAutomatic ? 10 : 12)
                    .padding(.trailing, tile.isAutomatic ? PanelColumns.markEnd : 6)
            }
        case .panel:
            HStack(spacing: 0) {
                name.fixedSize().modifier(measured)
                Spacer(minLength: tile.isAutomatic ? 6 : 3)
                check
            }
            .padding(.leading, PanelColumns.inset)
            .padding(.trailing, tile.isAutomatic ? PanelColumns.markEnd : 6)
            .frame(minWidth: width)
            .fixedSize()
            .frame(height: 44)
        }
    }

    /// Of an automatic tile.
    private var measured: some ViewModifier { WidthReport(width: tile.isAutomatic ? $words : nil) }

    /// Number and unit in one line, "Automatic" after it, or under it where both are too wide.
    @ViewBuilder private var line: some View {
        if hasNumber {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    number
                    if tile.isAutomatic { name }
                }
                VStack(alignment: .leading, spacing: 2) {
                    number
                    if tile.isAutomatic { name }
                }
            }
        } else {
            name
        }
    }

    private var number: some View {
        TileNumber(tile: tile, shape: shape)
    }

    private var name: some View {
        tile.title.sheetText(.small, .medium)
    }

    private var check: some View {
        CheckMark(palette: palette, isSmall: shape == .panel).opacity(isChosen ? 1 : 0)
    }
}

private struct WidthReport: ViewModifier {
    let width: Binding<CGFloat>?

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width?.wrappedValue = $0 }
    }
}

/// The value in the rounded digits of the big temperature, and its unit where the name does not say it.
private struct TileNumber<Choice: UnitChoice>: View {
    let tile: UnitTile<Choice>
    let shape: TileShape

    @ScaledMetric(relativeTo: .title) private var size = 30
    @ScaledMetric(relativeTo: .title) private var tightSize = 27

    var body: some View {
        if let words = tile.words {
            let isTight = shape == .columns(3, isTight: true)
            let isPanel = shape == .panel
            let size = isPanel ? 22 : isTight ? tightSize : size
            // There a temperature has only its ring. The tiles beside it say which is which.
            let isRinged = isPanel && words.sign.hasPrefix("°")
            let number = Text(verbatim: isRinged ? words.number + "°" : words.number)
                .font(.system(size: size, weight: .medium, design: .rounded))
                .tracking(-0.03 * size)
            // Leaves room for the check mark beside a long number.
            let sign = Text(verbatim: words.sign).sheetText(isTight ? .smallest : .small, .medium)
            let line = HStack(alignment: .firstTextBaseline, spacing: 3) {
                number
                if tile.isAutomatic && !isRinged || shape == .lines { sign }
            }
            Group {
                if shape == .lines {
                    // The largest text on a narrow phone has no room for both beside each other.
                    ViewThatFits(in: .horizontal) {
                        line
                        VStack(alignment: .leading, spacing: 0) {
                            number
                            sign
                        }
                    }
                } else {
                    line
                }
            }
            .lineLimit(1)
        }
    }
}

private struct CheckMark: View {
    let palette: Palette
    let isSmall: Bool

    @ScaledMetric(relativeTo: .subheadline) private var size = 13

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: isSmall ? 11 : size, weight: .medium))
            .foregroundStyle(Color(palette.blue))
            .accessibilityHidden(true)
    }
}

private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// Tiles of one size, as wide as the columns make them.
private struct TileRows: Layout {
    let columns: Int

    private static let spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let tile = tile(subviews)
        let least = tile.width * CGFloat(columns) + Self.spacing * CGFloat(columns - 1)
        let rows = CGFloat((subviews.count + columns - 1) / columns)
        return CGSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? least,
            height: tile.height * rows + Self.spacing * (rows - 1))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let height = tile(subviews).height
        let width = (bounds.width - Self.spacing * CGFloat(columns - 1)) / CGFloat(columns)
        for (index, view) in subviews.enumerated() {
            view.place(
                at: CGPoint(
                    x: bounds.minX + CGFloat(index % columns) * (width + Self.spacing),
                    y: bounds.minY + CGFloat(index / columns) * (height + Self.spacing)),
                proposal: ProposedViewSize(width: width, height: height))
        }
    }

    /// The widest and the highest of all.
    private func tile(_ subviews: Subviews) -> CGSize {
        subviews.reduce(into: .zero) { size, view in
            let own = view.sizeThatFits(.unspecified)
            size = CGSize(width: max(size.width, own.width), height: max(size.height, own.height))
        }
    }
}

#if os(macOS)
/// One stop for the Tab key. The arrows choose, as in a group of radio buttons.
private struct ArrowKeys<Choice: Hashable, Tiles: View>: View {
    let tiles: [Choice]
    @Binding var choice: Choice
    @ViewBuilder let buttons: Tiles

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        HStack(spacing: 4) { buttons.focusable(false) }
            .focusable(interactions: .edit)
            .onMoveCommand { direction in
                let isBack = direction == .up || direction == (layoutDirection == .rightToLeft ? .right : .left)
                guard let index = tiles.firstIndex(of: choice) else { return }
                choice = tiles[max(0, min(tiles.count - 1, index + (isBack ? -1 : 1)))]
            }
    }
}
#endif
