/// Where the cross in the corner leads.
enum RoadWayOut: Sendable, Hashable {
    /// Ends first what lies over the page: the field that takes words, or the warnings.
    case cover
    case close
    /// Gives up what was chosen or is being looked for: back to the drive that is there, or else to the two fields.
    case drive, ends
}

extension RoadPageState {
    func wayOut(at rest: RoadStage.Rest, isCovered: Bool = false) -> RoadWayOut {
        if isCovered { return .cover }
        return switch content(at: rest) {
        case .drive: .close
        case .ends: drive == nil ? .close : .drive
        case .search: drive == nil ? .ends : .drive
        }
    }
}
