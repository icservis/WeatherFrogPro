import SwiftUI
import WeatherFrogKit

/// What is done with the marked point: a name, its weather, and the list of pinned places.
struct MapForm: View {
    @Bindable var model: PinModel
    let credit: CreditModel.Credit
    let stand: MapFormStand
    let palette: Palette
    let choose: (Place) -> Void
    /// In a wide window. There the rows lie beside each other, see `MapPanel.swift`.
    var wide: WideMapStage?
    /// Marks the middle of the map, for which a phone has a button on it.
    var markMiddle: () -> Void = {}
    /// How high it would like to be.
    @Binding var content: CGFloat

    @FocusState private var isTyping: Bool
    @ScaledMetric(relativeTo: .title2) private var line = 28
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                Group { if let wide, wide.hasRows { panel(wide) } else { rows } }
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { content = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .plainScrollEdge()
            .onChange(of: stand.lift) {
                if isTyping, !hasFieldAlone, typeSize.isAccessibilitySize || wide != nil {
                    withAnimation(wide != nil && reduceMotion ? nil : .default) {
                        scroll.scrollTo(FieldID(), anchor: .center)
                    }
                }
            }
        }
        .frame(width: wide.flatMap { $0.isBeside ? $0.formWidth + $0.stage.bar : nil }, height: stand.height)
        .clipShape(.rect(topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
        .background(alignment: .top) { FormPaper(palette: palette) }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !hasFieldAlone {
                words
                    .frame(minHeight: line, alignment: .leading)
                    // Beside the credit, which can stretch, the stack would give it a line too little.
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }
            if let wide, !wide.isBeside {
                Button(action: markMiddle) { Label("Use the middle of the map", systemImage: "scope") }
                    .buttonStyle(WideButtonStyle(palette: palette))
                    .padding(.bottom, 10)
            }
            // There from the start: if they came with the pin, the form would grow under the finger.
            field
                .padding(.bottom, 10)
            buttons
            WeatherCreditView(credit: credit, palette: palette)
                .padding(.top, 14)
            #if SAMPLE_WEATHER
            if wide != nil { SampleLabel().padding(.top, 14) }
            #endif
        }
        .padding(.horizontal, wide?.stage.margin ?? Stage.margin)
        .padding(.trailing, wide?.stage.bar ?? 0)
        .padding(.top, hasFieldAlone && typeSize.isAccessibilitySize ? 8 : 22)
        .padding(.bottom, foot)
    }

    /// Beside the map of a phone on its side there is no room for more over the keyboard.
    private var hasFieldAlone: Bool { wide?.isBeside == true && stand.lift > 0 }

    private var foot: CGFloat {
        #if SAMPLE_WEATHER
        // The label of a sample stands there, see `MapPage`.
        typeSize.isAccessibilitySize && wide == nil ? 88 : 32
        #else
        32
        #endif
    }

    @ViewBuilder var words: some View {
        switch model.step {
        case .empty:
            Text("Tap the map to set a pin.")
                .font(wide == nil ? nil : .wide(.body))
                .tracking(-0.25)
                .foregroundStyle(Color(palette.ink2))
        case .finding:
            // The line keeps its height.
            Text(verbatim: " ").accessibilityHidden(true)
        case .set(let place), .kept(let place):
            Text(verbatim: place.unnamedPinName())
                .font((wide == nil ? Font.title2 : .wide(.title2)).weight(.semibold))
                .tracking(-0.44)
                // The same height in every state, or the map would move under the pin.
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.5)
                .accessibilityAddTraits(.isHeader)
        }
    }

    var field: some View {
        SheetField(
            prompt: Text("Your own name"), text: $model.name, palette: palette, isLow: wide?.hasRows == true)
            .focused($isTyping)
            .submitLabel(.done)
            .onSubmit(model.keepName)
            .disabled(model.marked == nil)
            .opacity(model.marked == nil ? 0.5 : 1)
            .id(FieldID())
    }

    private var buttons: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    Group {
                        showWeather { ShowWeatherLabel() }
                        // One word, which would break anywhere beside the map.
                        pin { pinLabel.lineLimit(wide?.isBeside == true ? 1 : nil).minimumScaleFactor(0.5) }
                    }
                    // Each as high as its lines, like the words above.
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                // Both words of one size, also where only one of them is too long.
                OneTextSize {
                    HStack(spacing: 10) {
                        showWeather { AsWideAs(other: pinLabel) { ShowWeatherLabel() } }
                        pin { AsWideAs(other: ShowWeatherLabel()) { pinLabel } }
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
        }
        .buttonStyle(WideButtonStyle(palette: palette))
        // Not while a town is looked up, which would flicker.
        .disabled(model.marked == nil)
    }

    func showWeather(@ViewBuilder label: () -> some View) -> some View {
        Button {
            model.keepName()
            if let place = model.named { choose(place) }
        } label: {
            label()
        }
    }

    func pin(@ViewBuilder label: () -> some View) -> some View {
        Button(action: model.pin, label: label)
            // No button any more, but a state, as easy to read as before.
            .allowsHitTesting(!isKept)
            .accessibilityRemoveTraits(isKept ? .isButton : [])
    }

    private var pinLabel: some View { PinLabel(isPinned: isKept).imageScale(.small) }

    var isKept: Bool { if case .kept = model.step { true } else { false } }
}

private struct ShowWeatherLabel: View {
    @ScaledMetric(relativeTo: .title3) private var size = 19

    var body: some View { Text("Show weather").font(.system(size: size, weight: .semibold)) }
}

/// Asks for the room of the wider one of two neighbours, which share a line in halves.
private struct AsWideAs<Other: View, Content: View>: View {
    let other: Other
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            other.hidden().accessibilityHidden(true)
            content
        }
        // Less air than in a button over the whole width, or Czech would be smaller than the smallest text size.
        .padding(.horizontal, -8)
    }
}

private struct FieldID: Hashable {}

/// The form's own sheet on the map. It goes on below, where the keyboard may leave before the sheet does.
private struct FormPaper: View {
    let palette: Palette

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        // Without the light of a raised sheet, which would be a grey line on the dark map.
        shape
            .fill(Color(palette.paper))
            .overlay {
                // Half of the line is cut off with the shape.
                if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
            }
            .clipShape(shape)
            .padding(.bottom, -500)
            .accessibilityHidden(true)
    }
}
