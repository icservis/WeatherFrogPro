import SwiftUI
import WeatherFrogKit

extension SmallSky {
    /// The sky of a page behind a widget, from farther away: all of it is as much smaller as the frog is there.
    /// `nil` where a warning covers it all.
    init?(widget plan: WidgetPlan, family: WidgetLine.Family, weather: SkyWeather, look: WidgetLook) {
        guard plan.size.width > 1, let sheet = plan.sheets.first?.frame, sheet.height < plan.size.height else {
            return nil
        }
        let number = plan.number.map {
            CGRect(x: $0.x, y: $0.y, width: $0.figure.width, height: $0.figure.height)
        } ?? .zero
        // The clouds of a fair sky stand where nothing else does. A roof hangs over all of it, and a small piece of
        // it, seen from nearer, is calmer behind words than many clouds.
        let isFair = weather.cover <= .some && !weather.isFogged
        let share: CGFloat = !isFair ? 0.7 : family == .large ? 0.6 : 0.42
        let (free, rim): (CGFloat, CGFloat) = switch family {
        case .small, .rectangular: (max(plan.size.width * 0.44, number.maxX + 4), max(sheet.minY, 80))
        case .medium: (sheet.minX - 6, isFair ? sheet.minY + 26 : plan.size.height * 1.6)
        case .large: (max(plan.size.width * 0.5, number.maxX + 50), sheet.minY)
        }
        func far(_ frame: CGRect) -> CGRect {
            CGRect(
                x: frame.minX / share, y: frame.minY / share, width: frame.width / share, height: frame.height / share)
        }
        let size = CGSize(width: plan.size.width / share, height: plan.size.height / share)
        self.init(
            weather: weather, isDark: look.palette.isDark, size: plan.size,
            room: SkyRoom(
                size: size, rim: rim / share, quiet: plan.words.map(far),
                free: min(free / share, size.width - 90)...size.width),
            share: share, number: far(number), isCalmest: look.palette.outline != nil,
            stars: 0.62 / share)
        // White words need the deep colours farther down, dark ones the light ones farther up.
        horizon = (!isFair ? plan.horizon : isDim ? plan.horizon * 1.25 : plan.sunnyHorizon) / share
    }
}
