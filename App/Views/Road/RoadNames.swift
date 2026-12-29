import Foundation
import WeatherFrogKit

extension RoadDrive {
    /// What a stop is called, in the language of the device. The ends are called what the person chose.
    func name(of stop: RoadStop) -> String {
        switch stop.name {
        case .start: PlaceText.name(from)
        case .end: PlaceText.name(to)
        case .town(let town): town.name(in: Locale.current.language)
        case .unnamed:
            String(localized: "On the way", comment: "Stands for the name of a place on a road that no town is near.")
        }
    }
}
