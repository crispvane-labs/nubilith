import CoreLocation
import Foundation
import Security
#if canImport(WeatherKit)
import WeatherKit
#endif

/// Commercial / Mac App Store weather provider adapter backed by Apple WeatherKit.
/// Only surfaced in UI when the signed app bundle carries the `com.apple.developer.weatherkit` entitlement.
struct WeatherKitProvider: WeatherDataProvider {
    let providerName: String = "Apple Weather"

    static var isEntitled: Bool {
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(task, "com.apple.developer.weatherkit" as CFString, nil) else {
            return false
        }
        return (value as? Bool) == true
    }

    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot {
        guard let lat = location.latitude, let lon = location.longitude else {
            throw WeatherProviderError.missingCoordinates
        }
        guard SafeNumber.validCoordinates(latitude: lat, longitude: lon) else {
            throw WeatherProviderError.invalidCoordinates
        }

        #if canImport(WeatherKit)
        do {
            let clLocation = CLLocation(latitude: lat, longitude: lon)
            let weather = try await WeatherService.shared.weather(for: clLocation)
            let current = weather.currentWeather

            let condition = mapCondition(current.condition, isDaylight: current.isDaylight)
            let hourlyPoints = weather.hourlyForecast.prefix(24).map { item in
                HourlyForecastPoint(
                    id: "\(item.date.timeIntervalSince1970)",
                    timestamp: item.date,
                    temperatureCelsius: SafeNumber.clamp(item.temperature.converted(to: .celsius).value, min: -100, max: 70),
                    precipitationProbability: SafeNumber.roundedInt(SafeNumber.clamp(item.precipitationChance * 100, min: 0, max: 100)),
                    condition: mapCondition(item.condition, isDaylight: item.isDaylight)
                )
            }

            let dailyPoints = weather.dailyForecast.prefix(10).map { day in
                DailyForecastPoint(
                    id: "\(day.date.timeIntervalSince1970)",
                    date: day.date,
                    lowCelsius: SafeNumber.clamp(day.lowTemperature.converted(to: .celsius).value, min: -100, max: 70),
                    highCelsius: SafeNumber.clamp(day.highTemperature.converted(to: .celsius).value, min: -100, max: 70),
                    precipitationProbability: SafeNumber.roundedInt(SafeNumber.clamp(day.precipitationChance * 100, min: 0, max: 100)),
                    condition: mapCondition(day.condition, isDaylight: true)
                )
            }

            let today = weather.dailyForecast.first
            let metrics = WeatherMetrics(
                uvIndex: SafeNumber.clamp(Double(current.uvIndex.value), min: 0, max: 20),
                precipitationMm: today.map { SafeNumber.clamp($0.precipitationAmountByType.precipitation.converted(to: .millimeters).value, min: 0, max: 500) },
                windSpeedKmh: SafeNumber.clamp(current.wind.speed.converted(to: .kilometersPerHour).value, min: 0, max: 500),
                windDirectionDegrees: SafeNumber.clamp(
                    (current.wind.direction.converted(to: .degrees).value.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360),
                    min: 0,
                    max: 360
                ),
                humidityPercent: SafeNumber.roundedInt(SafeNumber.clamp(current.humidity * 100, min: 0, max: 100)),
                feelsLikeCelsius: SafeNumber.clamp(current.apparentTemperature.converted(to: .celsius).value, min: -100, max: 75),
                visibilityKm: SafeNumber.clamp(current.visibility.converted(to: .kilometers).value, min: 0, max: 500),
                pressureHpa: SafeNumber.clamp(current.pressure.converted(to: .hectopascals).value, min: 850, max: 1100),
                sunrise: today?.sun.sunrise,
                sunset: today?.sun.sunset,
                airQualityIndex: nil,
                airQualityCategory: nil
            )

            let advisories: [WeatherAdvisory] = (weather.weatherAlerts ?? []).prefix(20).enumerated().map { idx, alert in
                WeatherAdvisory(
                    id: "wk-alert-\(idx)",
                    headline: alert.summary,
                    summary: "Issued by \(alert.source). Open official bulletin for full safety guidance.",
                    severity: "\(alert.severity)",
                    detailsURL: alert.detailsURL.absoluteString
                )
            }

            return WeatherSnapshot(
                locationID: location.id,
                fetchedAt: Date(),
                isDaytime: current.isDaylight,
                isReferenceData: false,
                isCachedOffline: false,
                temperatureCelsius: SafeNumber.clamp(current.temperature.converted(to: .celsius).value, min: -100, max: 70),
                highCelsius: dailyPoints.first?.highCelsius,
                lowCelsius: dailyPoints.first?.lowCelsius,
                condition: condition,
                paraphrasedSummary: "\(condition.summaryLabel) • winds near \(SafeNumber.roundedInt(metrics.windSpeedKmh ?? 0)) km/h",
                hourly: hourlyPoints,
                daily: dailyPoints,
                metrics: metrics,
                advisories: advisories,
                providerAttribution: "Weather data provided by Apple Weather",
                providerLegalURL: "https://weatherkit.apple.com/legal-attribution.html",
                planetaryNotes: nil,
                licenseURL: nil,
                utcOffsetSeconds: nil
            )
        } catch {
            throw WeatherProviderError.weatherKitProvisioningRequired(error.localizedDescription)
        }
        #else
        throw WeatherProviderError.weatherKitProvisioningRequired("WeatherKit framework unavailable on this build target")
        #endif
    }

    #if canImport(WeatherKit)
    private func mapCondition(_ condition: WeatherCondition, isDaylight: Bool) -> WeatherConditionKind {
        switch condition {
        case .clear, .mostlyClear, .hot:
            return isDaylight ? .clearDay : .clearNight
        case .partlyCloudy:
            return isDaylight ? .partlyCloudyDay : .partlyCloudyNight
        case .mostlyCloudy, .cloudy:
            return .overcast
        case .foggy, .haze, .smoky:
            return .fogMist
        case .drizzle:
            return .drizzle
        case .rain, .sunShowers:
            return .rain
        case .heavyRain:
            return .heavyRain
        case .thunderstorms, .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms, .tropicalStorm, .hurricane:
            return .thunderstorm
        case .snow, .heavySnow, .flurries, .sleet, .freezingDrizzle, .freezingRain, .wintryMix, .blizzard, .blowingSnow, .hail:
            return .snowSleet
        case .windy, .breezy, .blowingDust:
            return .windy
        default:
            return .offlineUnknown
        }
    }
    #endif
}
