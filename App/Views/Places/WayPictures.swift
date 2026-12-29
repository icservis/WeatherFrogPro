import SwiftUI
import WeatherFrogKit

/// A little land with a river, streets and the pin of this app. Drawn here, not a picture of any map.
struct MapPicture: View {
    let palette: Palette

    var body: some View {
        GeometryReader { room in
            Canvas { context, size in paint(context, size) }
                .overlay { pin(min(27, room.size.height * 0.62)) }
        }
        // It says nothing that reads from one side.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func pin(_ size: CGFloat) -> some View {
        Image(systemName: "mappin.circle.fill")
            .font(.system(size: size))
            .foregroundStyle(.white, Color(palette.blue))
            .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
    }

    private func paint(_ context: GraphicsContext, _ size: CGSize) {
        let (width, height, isDark) = (size.width, size.height, palette.isDark)
        func color(_ light: UInt32, _ dark: UInt32) -> GraphicsContext.Shading {
            .color(Color(LinearColor(hex: isDark ? dark : light)))
        }
        context.fill(Path(CGRect(origin: .zero, size: size)), with: color(0xdeedd1, 0x294240))
        var woods = Path()
        woods.addEllipse(in: CGRect(x: width * 0.62, y: -height * 0.35, width: width * 0.5, height: height * 0.95))
        woods.addEllipse(in: CGRect(x: -width * 0.1, y: height * 0.55, width: width * 0.42, height: height * 0.8))
        context.fill(woods, with: color(0xbfe0b0, 0x2e574a))
        var river = Path()
        river.move(to: CGPoint(x: -8, y: height * 0.32))
        river.addCurve(
            to: CGPoint(x: width + 8, y: height * 0.82), control1: CGPoint(x: width * 0.34, y: -height * 0.1),
            control2: CGPoint(x: width * 0.5, y: height * 1.25))
        context.stroke(
            river, with: color(0x8ccff5, 0x3373a8), style: StrokeStyle(lineWidth: height * 0.17, lineCap: .round))
        var streets = Path()
        for (from, to) in [((0.18, -0.07), (0.4, 1.07)), ((-0.03, 0.81), (1.03, 0.13)), ((0.8, -0.07), (0.7, 1.07))] {
            streets.move(to: CGPoint(x: width * from.0, y: height * from.1))
            streets.addLine(to: CGPoint(x: width * to.0, y: height * to.1))
        }
        context.stroke(streets, with: .color(.white.opacity(isDark ? 0.28 : 0.95)), lineWidth: 2.5)
    }
}

/// The line of a drive under its skies, as its page unfolds it: dry, through rain, and dry again.
struct RoadPicture: View {
    let palette: Palette

    var body: some View {
        GeometryReader { room in
            let (width, height) = (room.size.width, room.size.height)
            let line = Self.line(in: room.size)
            let sign = min(17, height * 0.36, width * 0.17)
            ZStack {
                LinearGradient(stops: Self.sky, startPoint: .leading, endPoint: .trailing)
                line.stroke(.white, style: Self.pen(min(8, height * 0.2)))
                line.stroke(
                    LinearGradient(stops: ground, startPoint: .leading, endPoint: .trailing),
                    style: Self.pen(min(5, height * 0.12)))
                sun(sign * 1.1).position(x: width * 0.2, y: height * 0.28)
                cloud("cloud.rain.fill", sign).position(x: width * 0.52, y: height * 0.36)
                cloud("cloud.fill", sign * 0.9)
                    .background { sun(sign * 0.72).offset(x: sign * 0.4, y: -sign * 0.3) }
                    .position(x: width * 0.81, y: height * 0.31)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func sun(_ size: CGFloat) -> some View {
        SunSign(isDark: false).scaleEffect(size / 28).frame(width: size, height: size)
    }

    private func cloud(_ name: String, _ size: CGFloat) -> some View {
        WeatherSymbol(name: name, palette: palette.onSkies(isHot: false)).font(.system(size: size))
    }

    private var ground: [Gradient.Stop] {
        let (dry, rain) = (palette.road(.dry), palette.road(.rain))
        return [
            .init(color: dry, location: 0.3), .init(color: rain, location: 0.4), .init(color: rain, location: 0.62),
            .init(color: dry, location: 0.72),
        ]
    }

    private static let sky = [(0x5ca8f2, 0), (0x80b8eb, 0.28), (0x546680, 0.5), (0x66809e, 0.68), (0x6bb3f2, 1)].map {
        Gradient.Stop(color: Color(LinearColor(hex: $0.0)), location: $0.1)
    }

    private static func pen(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }

    private static func line(in size: CGSize) -> Path {
        let points = [(-0.04, 0.62), (0.2, 0.62), (0.52, 0.84), (0.82, 0.55), (1.04, 0.5)].map {
            CGPoint(x: size.width * $0.0, y: size.height * $0.1)
        }
        return Path { path in
            path.move(to: points[0])
            for (one, two) in zip(points, points.dropFirst()) {
                let middle = (one.x + two.x) / 2
                path.addCurve(
                    to: two, control1: CGPoint(x: middle, y: one.y), control2: CGPoint(x: middle, y: two.y))
            }
        }
    }
}
