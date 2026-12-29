import SwiftUI
import WeatherFrogKit

/// The stop that is read: the number, when one is there, its weather and its name. Without weather the words alone.
struct RoadNow: View, Equatable {
    let words: RoadWords
    let palette: Palette
    let hasLargeText: Bool

    static let height: CGFloat = 78

    var body: some View {
        Group {
            if hasLargeText {
                VStack(alignment: .leading, spacing: 12) {
                    figure
                    lines
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    figure
                    lines
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.top, 10)
                        // The last line may reach a little under the foot of the number.
                        .padding(.bottom, -3)
                }
                .frame(minHeight: Self.height, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: words.spoken))
    }

    @ViewBuilder private var figure: some View {
        if let degrees = words.degrees {
            let figure = TemperatureFigure(degrees, height: Self.height)
            ZStack(alignment: .topLeading) {
                FigurePaint(path: figure.outline, scale: Self.height / Stage.figureHeight, palette: ink)
                FigurePaint(path: figure.ring, scale: Self.height / Stage.figureHeight, palette: ink)
            }
            .frame(width: figure.width, height: figure.height, alignment: .topLeading)
            // Digits run from left to right in every language.
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: words.title).roadFont(.title3, .semibold)
            Text(verbatim: words.town).roadFont(.body, .medium)
            Text(verbatim: words.detail).roadFont(.subheadline).foregroundStyle(Color(palette.ink2))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// On the sheet the number has the colour of its words.
    private var ink: Palette {
        var palette = palette
        palette.figure = [palette.ink, palette.ink, palette.ink]
        return palette
    }
}
