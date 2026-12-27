import Foundation
import SwiftUI
import WeatherFrogKit

/// All that the chart is worked out from. A page that is handed the same once more, by whatever changed around it,
/// makes nothing new. The hour that is read is not in it.
struct GraphSubject: Sendable, Equatable {
    let placeName: String
    /// What has expired is never shown.
    let forecast: Forecast?
    let timeZone: TimeZone
    /// To the quarter of an hour. No hour and no day begins in between, in no time zone.
    let now: Date
    let format: WeatherFormat
    let credit: CreditModel.Credit
    let localTimeNote: LocalizedStringResource?
    let pinned: Int?
    let hasClose: Bool
    let wide: WideStage?
    let sight: CGFloat?

    /// The room, and what the system keeps of it for itself.
    let size: CGSize
    let safe: HourStage.Safe
    let typeSize: DynamicTypeSize
    let isMirrored: Bool
    let isDark: Bool
    let hasIncreasedContrast: Bool

    init(
        placeName: String, forecast: Forecast, timeZone: TimeZone, now: Date, format: WeatherFormat,
        credit: CreditModel.Credit, localTimeNote: LocalizedStringResource?, pinned: Int?, hasClose: Bool,
        wide: WideStage?, sight: CGFloat? = nil, size: CGSize, safe: HourStage.Safe, typeSize: DynamicTypeSize,
        isMirrored: Bool, isDark: Bool, hasIncreasedContrast: Bool
    ) {
        self.placeName = placeName
        self.forecast = forecast.unexpired(at: now)
        self.timeZone = timeZone
        let quarter: TimeInterval = 15 * 60
        self.now = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / quarter).rounded(.down) * quarter)
        self.format = format
        self.credit = credit
        self.localTimeNote = localTimeNote
        self.pinned = pinned
        self.hasClose = hasClose
        self.wide = wide
        self.sight = sight
        self.size = size
        self.safe = safe
        self.typeSize = typeSize
        self.isMirrored = isMirrored
        self.isDark = isDark
        self.hasIncreasedContrast = hasIncreasedContrast
    }
}
