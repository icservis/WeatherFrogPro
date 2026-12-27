import SwiftUI
import WeatherFrogKit

/// Over the list of a wide window: the button that closes it, the search and the title of the first group.
struct ColumnHead: View {
    let window: WindowState
    let column: PlacesColumn
    let palette: Palette
    /// Words on the glass.
    let ink: LinearColor
    let isToggleBlue: Bool
    let heading: PlacesPlan.Heading?
    /// The search is on.
    let isActive: Bool
    @Binding var text: String
    @Binding var isEditing: Bool
    let focus: FocusState<ColumnFocus?>.Binding
    let open: () -> Void
    let close: () -> Void
    let submit: () -> Void
    let step: (Int) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            toggle.placed(column.toggle).accessibilitySortPriority(3)
            field.placed(column.field).accessibilitySortPriority(2)
            if let heading, !isActive {
                HStack(spacing: 8) {
                    ColumnTitle(heading: heading).fixedSize()
                    Spacer(minLength: 0)
                    if isEditing { done }
                }
                .foregroundStyle(Color(palette.words))
                .padding(.leading, PlacesColumn.margin)
                .padding(.trailing, 14)
                .frame(width: column.size.width, height: 20)
                .offset(y: column.title)
                .transition(.opacity)
            }
        }
        .frame(width: column.size.width, height: column.first, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }

    /// Marks what is open.
    private var accent: LinearColor { isToggleBlue ? palette.blue : ink }

    private var toggle: some View {
        var colors = palette
        colors.ink = accent
        let title = PlacesToggleTitle(isShown: true).title
        return FloatingCapsule(
            items: [FloatingCapsule.Item(title: title, symbol: "list.bullet") { window.togglePlaces() }],
            palette: colors,
            size: FloatingCapsule.Size(
                button: CGSize(width: 44, height: 44), sides: (column.toggle.height - 44) / 2, ends: 0,
                symbol: column.isMac ? 15.5 : 17),
            isOnSky: true)
    }

    private var done: some View {
        Button("Done") { withAnimation(.smooth(duration: 0.3)) { isEditing = false } }
            .buttonStyle(FadingButtonStyle())
            .wideText(.subheadline, weight: .semibold)
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            .contentShape(.rect)
            .padding(.vertical, -12)
    }

    // MARK: The search

    private var textSize: WideText { column.isMac ? .subheadline : .body }

    private var field: some View {
        HStack(spacing: 7) {
            if isActive {
                glass
                TextField(text: $text, prompt: Text("Find a town").foregroundStyle(Color(ink))) {
                    Text("Find a town")
                }
                .textFieldStyle(.plain)
                .focused(focus, equals: .field)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit(submit)
                .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                    step(press.key == .upArrow ? -1 : 1)
                    return .handled
                }
                clear
            } else {
                // Only a button until somebody looks for a town: a field would take the keys of the window.
                Button(action: open) {
                    HStack(spacing: 7) {
                        glass
                        Text("Find a town").lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(FadingButtonStyle())
                .accessibilityAddTraits(.isSearchField)
            }
        }
        .font(.wide(textSize))
        .tracking(-0.2)
        .foregroundStyle(Color(ink))
        .padding(.leading, 14)
        .padding(.trailing, isActive ? 0 : 14)
        .frame(height: 44)
        // On the Mac it is drawn lower than it can be pressed.
        .padding(.vertical, (column.field.height - 44) / 2)
        .modifier(SkyGlass(palette: palette, shape: Capsule(style: .circular)))
        .overlay {
            if isActive {
                Capsule(style: .circular).strokeBorder(Color(accent), lineWidth: 2).allowsHitTesting(false)
            }
        }
    }

    private var glass: some View {
        Image(systemName: "magnifyingglass")
            .font(.system(size: column.isMac ? 13 : 14.5, weight: .semibold))
            .frame(width: column.isMac ? 17 : 19)
            .drawnInItsColour()
            .accessibilityHidden(true)
    }

    private var clear: some View {
        Button(action: close) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 15.5))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(FadingButtonStyle())
        .accessibilityLabel(Text("Close", comment: "Spoken for the cross that closes a page."))
    }
}

/// What the keys go to.
enum ColumnFocus: Hashable {
    case field, list
}

extension View {
    /// At its place in the column, whose beginning is at the other side in a language that runs from the right.
    fileprivate func placed(_ frame: CGRect) -> some View {
        self.frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
    }
}
