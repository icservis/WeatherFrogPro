import Foundation

extension RoadHours {
    /// Under the slider: "9", at the end of the day "24", and "9 AM" where the clock has twelve hours.
    func name(of mark: Mark, locale: Locale) -> String {
        guard hasLongNames(locale) else { return mark.hour.formatted(.number.locale(locale)) }
        let length = dates.upperBound.timeIntervalSince(dates.lowerBound)
        return HourName.text(dates.lowerBound.addingTimeInterval(mark.share * length), timeZone: zone, locale: locale)
    }

    func hasLongNames(_ locale: Locale) -> Bool {
        switch locale.hourCycle {
        case .oneToTwelve, .zeroToEleven: true
        case .zeroToTwentyThree, .oneToTwentyFour: false
        @unknown default: false
        }
    }
}
