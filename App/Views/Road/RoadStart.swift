import SwiftUI
import WeatherFrogKit

/// Where from and where to, and the places of the person. While one types, the towns found stand in their place.
struct RoadStart: View {
    let state: RoadPageState
    let stage: RoadStage
    let palette: Palette
    @Binding var typing: RoadPageState.End?
    let actions: RoadActions
    /// From the edge to the last of the places that are to be seen.
    let measured: (CGFloat) -> Void

    @State private var search: TownSearch
    @State private var answer: TownAnswer?
    @State private var townReturn = TownReturn()
    /// The rows change their places, and a second tap would hit what has come under the finger.
    @State private var isChanging = false
    @State private var headHeight: CGFloat = 0
    @State private var listHeight: CGFloat = 0
    @Environment(\.keyboardOnSheet) private var keyboard
    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        state: RoadPageState, stage: RoadStage, palette: Palette, towns: TownList?,
        typing: Binding<RoadPageState.End?>, actions: RoadActions, measured: @escaping (CGFloat) -> Void
    ) {
        (self.state, self.stage, self.palette, self.actions) = (state, stage, palette, actions)
        self.measured = measured
        _typing = typing
        _search = State(initialValue: TownSearch(towns: towns))
    }

    var body: some View {
        let offers = RoadOffers(state, typing: typing, words: search.text, answer: answer)
        // In the largest text the fields alone may be higher than the sheet.
        let isLoose = typeSize.isAccessibilitySize && typing == nil
        VStack(spacing: 0) {
            if !isLoose { head(offers) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if isLoose { head(offers) }
                    RoadOfferList(
                        offers: offers, palette: palette, inSight: stage.placesInSight,
                        choose: { choose($0, as: offers.end) }, measured: { listHeight = $0 })
                        .padding(.horizontal, Stage.margin)
                }
            }
            .allowsHitTesting(!isChanging)
            // What the keyboard covers can be scrolled over it.
            .contentMargins(.bottom, (keyboard > 0 ? keyboard : stage.safeBottom) + 8, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .plainScrollEdge()
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: isLoose ? 0 : RoadOfferList.air)
                    Color.black
                }
            }
        }
        // The sheet stays. What the keyboard covers comes in the environment.
        .ignoresSafeArea(.keyboard)
        .onChange(of: near, initial: true) { search.near = near }
        .onChange(of: search.text) { townReturn.type(search.text) }
        .onChange(of: search.outcome) {
            answer = .after(answer, of: search)
            if search.outcome != .nothing, townReturn.answer(to: search.text) { chooseBest() }
        }
        .onChange(of: typing) { (search.text, isChanging) = ("", true) }
        .task(id: typing) {
            // As long as the sheet moves.
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { isChanging = false }
        }
        .onChange(of: headHeight + listHeight, initial: true) {
            if typing == nil { measured(headHeight + listHeight) }
        }
        #if SAMPLE_WEATHER
        // `-roadWords bud`, for pictures of the search.
        .onAppear {
            if RoadGround.isOn, typing != nil { search.text = UserDefaults.standard.string(forKey: "roadWords") ?? "" }
        }
        #endif
    }

    /// A town on a drive is one near its other end, or near where one is.
    private var near: Coordinate? {
        if case .place(let place) = typing.flatMap(state.other) { place.coordinate } else { state.here?.coordinate }
    }

    private func head(_ offers: RoadOffers) -> some View {
        RoadStartHead(
            from: state.from, to: state.to, palette: palette, typing: $typing, words: $search.text,
            isLow: stage.isLow
        ) {
            let isAnswered = search.outcome != .nothing && answer == TownAnswer(search.outcome)
            if townReturn.press(on: search.text, isAnswered: isAnswered) { chooseBest() }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headHeight = $0 }
    }

    private func chooseBest() {
        let offers = RoadOffers(state, typing: typing, words: search.text, answer: answer)
        if let best = offers.best { choose(best, as: offers.end) }
    }

    private func choose(_ end: RoadEnd, as field: RoadPageState.End) {
        actions.choose(end, field)
        if end == .here, state.here == nil { actions.askForLocation() }
        // With the other end known the road is looked for by itself.
        if state.other(than: field) != nil { actions.show(.low) }
        typing = nil
    }
}

/// The title and both fields. They stay where they are when no road was found.
struct RoadStartHead: View {
    let from, to: RoadEnd?
    let palette: Palette
    @Binding var typing: RoadPageState.End?
    @Binding var words: String
    /// Not where something else is to be heard first.
    var isSpoken = true
    /// Over the keyboard of a phone on its side only the open field has room.
    var isLow = false
    var submit: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Over the keyboard the largest title would leave no room for a town.
        let hasTitle = !(typeSize.isAccessibilitySize || isLow) || typing == nil
        VStack(alignment: .leading, spacing: 18) {
            if hasTitle {
                Text("Weather on the road")
                    .roadFont(.title2, .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(RoadSpoken(isOn: isSpoken))
            }
            RoadFields(
                from: from, to: to, palette: palette, typing: $typing, words: $words, isLow: isLow, submit: submit)
        }
        .padding(.top, isLow && typing != nil ? 18 : 30)
        .padding(.horizontal, Stage.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
