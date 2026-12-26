/// The models of the open windows, so that what stands beside them knows which was last in front.
struct WindowOrder<Model: AnyObject> {
    /// Of the window last in front. The last window of all leaves its model behind when it closes.
    private(set) var front: Model?
    /// The one last in front at the end.
    private var open: [Model] = []

    init() {}

    /// A window came, or got or lost the front.
    mutating func show(_ model: Model, isActive: Bool) {
        if isActive {
            open.removeAll { $0 === model }
            open.append(model)
        } else if !open.contains(where: { $0 === model }) {
            // One that opens behind the others was never in front.
            open.insert(model, at: 0)
        }
        front = open.last
    }

    mutating func close(_ model: Model) {
        open.removeAll { $0 === model }
        front = open.last ?? front
    }
}
