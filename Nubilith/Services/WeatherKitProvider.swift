import CoreLocation
import Foundation
#if canImport(WeatherKit)
import WeatherKit
#endif

/// Commercial / Mac App Store weather provider adapter backed by Apple WeatherKit.
/// Requires a signed Apple Developer WeatherKit App ID capability & provisioning profile.
struct WeatherKitProvider: WeatherDataProvider {
    let providerName: String = "Apple WeatherKit"

    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot {
        guard let lat = location.latitude, let lon = location.longitude else {
            throw WeatherProviderError.missingCoordinates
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
                    temperatureCelsius: item.temperature.converted(to: .celsius).value,
                    precipitationProbability: Int((item.precipitationChance * 100).rounded()),
                    condition: mapCondition(item.condition, isDaylight: item.isDaylight)
                )
            }

            let dailyPoints = weather.dailyForecast.prefix(10).map { day in
                DailyForecastPoint(
                    id: "\(day.date.timeIntervalSince1970)",
                    date: day.date,
                    lowCelsius: day.lowTemperature.converted(to: .celsius).value,
                    highCelsius: day.highTemperature.converted(to: .celsius).value,
                    precipitationProbability: Int((day.precipitationChance * 100).rounded()),
                    condition: mapCondition(day.condition, isDaylight: true)
                )
            }

            let today = weather.dailyForecast.first
            let metrics = WeatherMetrics(
                uvIndex: Double(current.uvIndex.value),
                precipitationMm: today?.precipitationAmountByType.precipitation.converted(to: .millimeters).value,
                windSpeedKmh: current.wind.speed.converted(to: .kilometersPerHour).value,
                windDirectionDegrees: current.wind.direction.converted(to: .degrees).value,
                humidityPercent: Int((current.humidity * 100).rounded()),
                feelsLikeCelsius: current.apparentTemperature.converted(to: .celsius).value,
                visibilityKm: current.visibility.converted(to: .kilometers).value,
                pressureHpa: current.pressure.converted(to: .hectopascals).value,
                sunrise: today?.sun.sunrise,
                sunset: today?.sun.sunset,
                airQualityIndex: nil,
                airQualityCategory: nil
            )

            let advisories: [WeatherAdvisory] = (weather.weatherAlerts ?? []).enumerated().map { idx, alert in
                WeatherAdvisory(
                    id: "wk-alert-\(idx)",
                    headline: alert.summary,
                    summary: "Issued by \(alert.source). Open details for full official bulletin.",
                    severity: "\(alert.severity)"
                )
            }

            return WeatherSnapshot(
                locationID: location.id,
                fetchedAt: Date(),
                isDaytime: current.isDaylight,
                isReferenceData: false,
                isCachedOffline: false,
                temperatureCelsius: current.temperature.converted(to: .celsius).value,
                highCelsius: dailyPoints.first?.highCelsius,
                lowCelsius: dailyPoints.first?.lowCelsius,
                condition: condition,
                paraphrasedSummary: "\(condition.summaryLabel) • winds near \(Int((metrics.windSpeedKmh ?? 0).rounded())) km/h",
                hourly: hourlyPoints,
                daily: dailyPoints,
                metrics: metrics,
                advisories: advisories,
                providerAttribution: "Weather data provided by Apple Weather",
                providerLegalURL: "https://weatherkit.apple.com/legal-attribution.html",
                planetaryNotes: nil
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
            return isDaylight ? .partlyCloudyDay : .partlyCloudyNight
        }
    }
    #endif
}
