import WeatherFrogKit

extension FrogMood {
    /// The sky decides, so he and the colours around him always say the same.
    init(_ backdrop: Backdrop) {
        switch backdrop {
        case .sun, .cloud: self = .awake
        case .rain: self = .rainy
        case .heat: self = .squinting
        case .night, .frost: self = .sleepy
        }
    }
}
