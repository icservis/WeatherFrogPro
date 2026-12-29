import SwiftUI

/// While the road is looked for, and when it could not be found.
struct RoadTrouble: View {
    let state: RoadPageState
    let stage: RoadStage
    let palette: Palette
    @Binding var typing: RoadPageState.End?
    let actions: RoadActions
    /// From the edge to its end.
    let measured: (CGFloat) -> Void

    var body: some View {
        ScrollView {
            Group {
                if let problem = RoadProblem(state.search) { failure(problem) } else { looking }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured($0) }
        }
        .contentMargins(.bottom, stage.safeBottom, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
        .plainScrollEdge()
    }

    private var looking: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let to = state.to {
                Text(verbatim: to.name)
                    .roadFont(.title2, .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(spacing: 10) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Group {
                    if state.search == .locating {
                        Text("Looking for where you are…")
                    } else {
                        Text("Looking for the road…")
                    }
                }
                .roadFont(.body)
                .foregroundStyle(Color(palette.ink2))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .modifier(RoadSpoken())
        .padding(.top, 30)
        .padding(.horizontal, Stage.margin)
    }

    private func failure(_ problem: RoadProblem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Nothing is typed here: the tapped row becomes a field on the sheet that goes up.
            RoadStartHead(
                from: state.from, to: state.to, palette: palette, typing: $typing, words: .constant(""),
                isSpoken: false)
            Text(problem.sentence)
                .roadFont(.body)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(RoadSpoken())
                .padding(.top, 16)
                .padding(.horizontal, Stage.margin)
            ways(problem)
                .padding(.top, 4)
                .padding(.horizontal, Stage.margin)
        }
    }

    private func ways(_ problem: RoadProblem) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { buttons(problem) }
            VStack(alignment: .leading, spacing: 0) { buttons(problem) }
        }
        .buttonStyle(WayButtonStyle(palette: palette, font: .road(.body).weight(.medium)))
    }

    @ViewBuilder private func buttons(_ problem: RoadProblem) -> some View {
        switch problem.way {
        case .again: Button("Try again", systemImage: "arrow.clockwise", action: actions.findAgain)
        case .settings(let way): LocationWayButton(way: way, ask: {})
        }
        if problem.needsTown {
            Button { typing = .from } label: {
                Label {
                    Text("Start from a town", comment: "A button. The device's location is not known.")
                } icon: {
                    Image(systemName: "mappin")
                }
            }
        }
    }
}
