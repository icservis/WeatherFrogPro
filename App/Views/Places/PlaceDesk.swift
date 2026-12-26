import SwiftUI
import WeatherFrogKit

/// What a finger does with the list at the moment: a strip that is pushed aside, or one that is dragged.
@MainActor @Observable
final class PlaceDesk {
    /// The strip that shows its paper, with what can be done.
    private(set) var pushedID: Place.ID?
    /// How far to the left it lies.
    private(set) var push: CGFloat = 0
    /// How wide the actions under it are.
    var actionsWidth: CGFloat = 0

    private(set) var draggedID: Place.ID?
    private(set) var order: PlaceOrder?
    /// The edge of the dragged strip under the finger, from that of the first pinned one.
    private(set) var dragTop: CGFloat = 0
    /// Set for as long as a strip is dragged, so that the heights stay as they are.
    private(set) var isFrogFirst: Bool?

    /// The pinned places as they were before one was dragged.
    @ObservationIgnored private(set) var pinnedAtStart: [Place.ID]?
    /// The strips as they are laid out on the list, and how far that is scrolled.
    @ObservationIgnored var frames: [Place.ID: CGRect] = [:]
    @ObservationIgnored var scrolled: CGFloat = 0

    @ObservationIgnored private var pushStart: CGFloat?
    @ObservationIgnored private var dragStart: (top: CGFloat, scrolled: CGFloat)?
    @ObservationIgnored private var dragMoved: CGFloat = 0

    /// A strip in the window.
    func frameInWindow(_ id: Place.ID) -> CGRect? { frames[id]?.offsetBy(dx: 0, dy: -scrolled) }

    // MARK: Pushed to the left

    func push(_ id: Place.ID, by moved: CGFloat, usualWidth: CGFloat) {
        if pushedID != id {
            pushedID = id
            push = 0
            actionsWidth = usualWidth
            pushStart = 0
        }
        let start = pushStart ?? push
        pushStart = start
        let new = start - moved
        // Past its end it follows more slowly.
        push = max(0, new > actionsWidth ? actionsWidth + (new - actionsWidth) * 0.25 : new)
    }

    func endPush(speed: CGFloat?, animation: Animation?) {
        pushStart = nil
        guard pushedID != nil else { return }
        guard let speed, push - speed * 0.12 > actionsWidth / 2 else { return closePush(animation: animation) }
        withAnimation(animation) { push = actionsWidth }
    }

    func closePush(animation: Animation?) {
        guard let id = pushedID else { return }
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            push = 0
        } completion: {
            if self.pushedID == id, self.push == 0, self.pushStart == nil { self.pushedID = nil }
        }
    }

    // MARK: Dragged to another place

    /// The places in the order that a finger is giving them.
    func arranged(_ book: PlaceBook) -> PlaceBook {
        var book = book
        if let draggedID, let change = order?.change(of: draggedID, in: book.pinned.map(\.id)) {
            book.movePinned(fromOffsets: [change.from], toOffset: change.to)
        }
        return book
    }

    /// - Parameter frogRoom: none where no frog sits on the open strip.
    func drag(
        _ id: Place.ID, by moved: CGFloat, in plan: PlacesPlan, frogRoom: CGFloat = PlacesPlan.frogRoom,
        animation: Animation?
    ) {
        if draggedID != id {
            let pinned = plan.strips.filter(\.isPinned)
            let order = PlaceOrder(
                ids: pinned.map(\.id),
                heights: Dictionary(uniqueKeysWithValues: pinned.map { strip in
                    let room = PlacesPlan.lap + (strip.isUnderFrog ? frogRoom : 0)
                    return (strip.id, (frames[strip.id]?.height ?? plan.stripHeight + room) - room)
                }),
                openID: plan.strips.first(where: \.isOpen)?.id, frogRoom: frogRoom)
            draggedID = id
            isFrogFirst = plan.isFrogFirst
            self.order = order
            pinnedAtStart = order.ids
            dragStart = (order.top(of: id), scrolled)
        }
        dragMoved = moved
        follow(animation: animation)
    }

    /// Also while the list scrolls under a finger that rests.
    func follow(animation: Animation?) {
        guard let draggedID, let dragStart, var new = order else { return }
        dragTop = dragStart.top + dragMoved + scrolled - dragStart.scrolled
        new.move(draggedID, to: dragTop)
        if new != order { withAnimation(animation) { order = new } }
    }

    func endDrag(animation: Animation?, commit: () -> Void) {
        guard draggedID != nil else { return }
        withAnimation(animation) {
            commit()
            draggedID = nil
            order = nil
            isFrogFirst = nil
        }
        dragStart = nil
        pinnedAtStart = nil
    }

    var draggedTopInWindow: CGFloat? {
        guard draggedID != nil, let first = pinnedAtStart?.compactMap({ frames[$0]?.minY }).min() else { return nil }
        return first + dragTop - scrolled
    }
}
