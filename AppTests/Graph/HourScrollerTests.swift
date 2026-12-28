import AppKit
import SwiftUI
import Testing

/// The hours in a window that nobody sees.
@MainActor struct HourScrollerTests {
    @MainActor private final class Page {
        private(set) var hours: [Int] = []
        private(set) var walk: Binding<HourWalk>?
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 402, height: 300), styleMask: .borderless, backing: .buffered,
            defer: false)

        init(at hour: Int, on road: HourRoad) {
            window.isReleasedWhenClosed = false
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.contentView = NSHostingView(
                rootView: Hours(road: road, walk: HourWalk(at: hour)) { [weak self] in
                    self?.hours.append($0)
                } appears: { [weak self] in
                    self?.walk = $0
                })
            window.orderBack(nil)
        }

        var clip: NSClipView? {
            func find(_ view: NSView) -> NSScrollView? {
                view as? NSScrollView ?? view.subviews.lazy.compactMap(find).first
            }
            return window.contentView.flatMap(find)?.contentView
        }
    }

    private struct Hours: View {
        let road: HourRoad
        @State var walk: HourWalk
        let reads: (Int) -> Void
        let appears: (Binding<HourWalk>) -> Void

        var body: some View {
            HourScroller(road: road, walk: Binding { walk } set: { walk = $0; reads($0.hour) }) {
                Color.clear.frame(width: road.content, height: 100)
            }
            .frame(width: road.window, height: 300)
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { appears($walk) }
        }
    }

    /// The system moved resting hours by more than half an hour. The one that read the offset and the one that put
    /// the hours back answered each other then, and the page never came to rest.
    @Test(arguments: [40.0, -40, 7]) func movedByTheSystemTheHoursGoBackAndNoOtherIsRead(_ way: Double) async throws {
        let road = HourRoadTests.Window.upright.road()
        let page = Page(at: 40, on: road)
        defer { page.window.close() }
        let place = road.offset(of: 40)
        func isThere() -> Bool { page.clip.map { abs($0.bounds.minX - place) <= 0.5 } ?? false }
        try await wait(for: isThere)

        let clip = try #require(page.clip)
        clip.setBoundsOrigin(CGPoint(x: clip.bounds.minX + way, y: 0))
        clip.enclosingScrollView?.reflectScrolledClipView(clip)
        #expect(!isThere())
        try await wait(for: isThere)
        // Two answers to one movement would go on.
        try await Task.sleep(for: .milliseconds(300))
        #expect(isThere())
        #expect(page.hours.allSatisfy { $0 == 40 }, "\(page.hours.count) hours read")
    }

    /// The page put the hours somewhere while a wheel turned. SwiftUI calls the movement over then, and every further
    /// notch was put back.
    @Test func underAWheelThatGoesOnTheHoursAreReadAndNotPutBack() async throws {
        let road = HourRoadTests.Window.upright.road()
        let page = Page(at: 40, on: road)
        defer { page.window.close() }
        func isAt(_ hour: Int) -> Bool {
            page.clip.map { abs($0.bounds.minX - road.offset(of: hour)) <= 0.5 } ?? false
        }
        try await wait { isAt(40) }

        let clip = try #require(page.clip), scroll = try #require(clip.enclosingScrollView)
        func turn(to place: CGFloat) {
            clip.setBoundsOrigin(CGPoint(x: place, y: 0))
            scroll.reflectScrolledClipView(clip)
        }
        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scroll)
        turn(to: road.offset(of: 43))
        try await wait { page.hours.last == 43 }
        try #require(page.walk).wrappedValue.stand(at: 50)
        try await wait { isAt(50) }

        let place = road.offset(of: 45) + 3
        turn(to: place)
        try await wait { page.hours.last == 45 }
        #expect(abs(clip.bounds.minX - place) <= 0.5)

        NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scroll)
        try await wait { isAt(45) }
        #expect(page.hours.last == 45)
    }

    private func wait(for isTrue: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(20)
        while !isTrue() {
            try #require(ContinuousClock.now < end)
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
