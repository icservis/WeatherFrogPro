/// How sure MET is about a symbol. Sent only in the Nordics.
public enum SymbolConfidence: Sendable, Hashable, Decodable {
    case certain
    case somewhatCertain
    case uncertain
    case unknown(String)

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        self = switch text {
        case "certain": .certain
        case "somewhat certain": .somewhatCertain
        case "uncertain": .uncertain
        default: .unknown(text)
        }
    }
}
