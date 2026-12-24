import CoreLocation
import Foundation
import WeatherKit

/// Apple's WeatherKit, called on this device. The only file group that imports WeatherKit.
public struct WeatherKitSource: WeatherSource {
    /// Apple gives about 240 hours at most.
    private static let hoursAhead: TimeInterval = 10 * 24 * 60 * 60

    public init() {}

    public func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
        // The running hour is still of interest, so start where it began.
        let start = Metric.startOfHour(Date())
        do {
            // Plain `.hourly` would stop after 25 hours.
            let (current, hourly, daily, alerts, availability) = try await WeatherService.shared.weather(
                for: location,
                including: .current,
                .hourly(startDate: start, endDate: start.addingTimeInterval(Self.hoursAhead)),
                .daily, .alerts, .availability)

            let currentExpiry = current.metadata.expirationDate
            let hoursExpiry = hourly.metadata.expirationDate
            let daysExpiry = daily.metadata.expirationDate
            let warnings = alerts ?? []
            let warningsExpiry = Metric.warningsExpiry(
                warnings: warnings.map(\.metadata.expirationDate),
                others: currentExpiry, hoursExpiry, daysExpiry)

            return Forecast(
                place: place,
                fetchedAt: Date(),
                current: Expiring(WeatherKitMapping.current(current), expires: currentExpiry),
                hours: Expiring(hourly.forecast.map(WeatherKitMapping.hour), expires: hoursExpiry),
                days: Expiring(daily.forecast.map(WeatherKitMapping.day), expires: daysExpiry),
                warnings: Expiring(
                    WarningReport(
                        coverage: WeatherKitMapping.coverage(availability.alertAvailability),
                        warnings: warnings.map(WeatherKitMapping.warning)),
                    expires: warningsExpiry))
        } catch {
            throw ForecastError.classify(error)
        }
    }

    public func credit() async throws(ForecastError) -> WeatherCredit? {
        do {
            let attribution = try await WeatherService.shared.attribution
            return WeatherCredit(
                serviceName: attribution.serviceName,
                markOnLightURL: attribution.combinedMarkLightURL,
                markOnDarkURL: attribution.combinedMarkDarkURL,
                legalPageURL: attribution.legalPageURL)
        } catch {
            throw ForecastError.classify(error)
        }
    }
}
