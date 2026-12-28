import CoreGraphics

/// The way between the places and the page of one of them. The sky of a place is its strip: it grows to the whole
/// screen and shrinks back, always behind the sheet, whose edge the frog holds all the way.
struct PlaceFlight: Sendable, Hashable {
    enum Way: Sendable, Hashable {
        case opens, closes
    }

    let way: Way
    /// The whole window.
    let size: CGSize
    /// From left to right.
    var sides = PageSides()
    /// Where the frog sat as it began.
    let start: FrogStand
    /// The strip on the list, with what lies under the next one, or `nil` when it has none there.
    let strip: CGRect?

    static let duration = 0.55
    /// From here on there are only a few points left to go, and the words of the new page can come out.
    static let arrival: CGFloat = 0.88
    /// The strip's own sky starts anew over so many points less than its height.
    static let stripFoot: CGFloat = 26
    /// How far the sky goes on under the edge of the sheet, and over how much of that it fades out.
    static let lap: CGFloat = 90
    static let fade: CGFloat = 44

    struct Picture: Sendable, Hashable {
        var sky: CGRect
        /// From the upper edge of the sky down to where its fields end.
        var skyUnit: CGFloat
        /// How far the sky is still the part that the strip shows of it: 1 is the strip, 0 the page.
        var slit: CGFloat
        var skyCorner: CGFloat
        var skyOpacity: Double
        var frog: FrogStand
        var paperOpacity: Double
        /// Of sky and sheet as one picture. If each came in for itself, one could see the sky through the sheet.
        var cover = 1.0
    }

    /// - Parameters:
    ///   - time: from 0 to 1.
    ///   - end: where the frog sits on the page that comes.
    func picture(at time: CGFloat, end: FrogStand) -> Picture {
        let ride = glide((time - 0.16) / 0.84)
        let frog = FrogStand(
            x: mix(start.x, end.x, ride), rim: mix(start.rim, end.rim, ride), width: mix(start.width, end.width, ride))
        switch way {
        case .opens: return opening(time, frog: frog, end: end)
        case .closes: return closing(time, frog: frog, ride: ride)
        }
    }

    private func opening(_ time: CGFloat, frog: FrogStand, end: FrogStand) -> Picture {
        let paper = Double(share((time - 0.1) / 0.5))
        guard let strip else {
            return Picture(
                sky: CGRect(x: 0, y: 0, width: size.width, height: foot(max(frog.rim, end.rim))),
                skyUnit: end.rim, slit: 0, skyCorner: 0, skyOpacity: 1, frog: frog, paperOpacity: 1, cover: paper)
        }
        let growth = glide((time - 0.1) / 0.55)
        let top = mix(strip.minY, 0, growth)
        // Never above where it began, or the strip would come out from under it once more.
        let foot = max(strip.maxY, mix(strip.maxY, foot(max(frog.rim, end.rim)), growth))
        return Picture(
            sky: sky(top: top, foot: foot, growth: growth),
            skyUnit: mix(strip.height - Self.stripFoot, end.rim, growth), slit: 1 - growth,
            skyCorner: Stage.corner * share(top / Stage.corner), skyOpacity: Double(share(time / 0.12)), frog: frog,
            paperOpacity: paper)
    }

    private func closing(_ time: CGFloat, frog: FrogStand, ride: CGFloat) -> Picture {
        let top = strip.map { mix(0, $0.minY, ride) } ?? 0
        let foot = mix(foot(frog.rim), frog.rim + Self.lap, ride)
        return Picture(
            sky: sky(top: top, foot: max(top, foot), growth: 1 - ride),
            skyUnit: max(1, mix(start.rim, (strip?.height ?? start.rim) - Self.stripFoot, ride)),
            slit: strip == nil ? 0 : ride,
            skyCorner: Stage.corner * share(top / Stage.corner),
            skyOpacity: strip == nil ? Double(1 - share((time - 0.3) / 0.5)) : 1,
            frog: frog, paperOpacity: 1, cover: Double(share(time / 0.2)))
    }

    /// How far down the sky of a page goes under a sheet, or beside one.
    private func foot(_ rim: CGFloat) -> CGFloat {
        sides.isEmpty ? rim + Self.lap : size.height + Self.fade
    }

    /// As wide as the strip, that is as the page, and in the end as the window.
    private func sky(top: CGFloat, foot: CGFloat, growth: CGFloat) -> CGRect {
        let left = mix(sides.leading, 0, growth)
        return CGRect(
            x: left, y: top, width: size.width - left - mix(sides.trailing, 0, growth), height: foot - top)
    }

    /// When the page that goes gives way to the one that comes: while neither can be seen, or on the way back
    /// once the sky and the sheet hide the page of the place.
    func showsNew(at time: CGFloat) -> Bool {
        switch way {
        case .opens: time >= 0.7
        case .closes: time >= 0.21
        }
    }
}

/// From rest to rest, quick at first and long in arriving.
private func glide(_ time: CGFloat) -> CGFloat {
    let left = 1 - share(time)
    return 1 - left * left * left * (4 - 3 * left)
}

private func mix(_ from: CGFloat, _ to: CGFloat, _ share: CGFloat) -> CGFloat {
    from + (to - from) * share
}

private func share(_ value: CGFloat) -> CGFloat {
    min(1, max(0, value))
}
