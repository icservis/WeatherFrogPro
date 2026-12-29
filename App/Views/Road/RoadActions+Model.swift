import SwiftUI

extension RoadActions {
    /// - Parameter rest: where the page is asked to rest. It hears only of changes: where a field was open meanwhile it
    ///   goes back to what is asked here by itself.
    init(
        _ model: RoadModel, rest: Binding<RoadStage.Rest>, askForLocation: @escaping () -> Void,
        close: @escaping () -> Void
    ) {
        self.init(
            read: { model.read($0) },
            leave: { model.leave(at: $0) },
            choose: { end, field in
                switch field {
                case .from: model.from = end
                case .to: model.to = end
                }
                if model.from != nil, model.to != nil { rest.wrappedValue = .low }
            },
            findAgain: { model.findAgain() },
            askAgain: { model.askAgain() },
            goBack: {
                model.goBack()
                rest.wrappedValue = model.drive == nil ? .start : .low
            },
            close: close,
            askForLocation: askForLocation,
            show: { rest.wrappedValue = $0 })
    }
}
