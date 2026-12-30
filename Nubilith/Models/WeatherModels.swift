import Foundation

enum WeatherConditionKind: String, Codable, CaseIterable, Sendable {
    case clearDay
    case clearNight
    case partlyCloudyDay
    case partlyCloudyNight
    case overcast
    case fogMist
    case drizzle
    case rain
    case heavyRain
    case thunderstorm
    case snowSleet
    case windy
    case planetaryReference
    case offlineUnknown

    var summaryLabel: String {
        switch self {
        case .clearDay: return "Clear Daylight"
        case .clearNight: return "Clear Night Sky"
        case .partlyCloudyDay: return "Sun with Passing Clouds"
        case .partlyCloudyNight: return "Partly Clouded Night"
        case .overcast: return "Dense Cloud Cover"
        case .fogMist: return "Low Mist & Fog"
        case .drizzle: return "Light Passing Drizzle"
        case .rain: return "Steady Rainfall"
        case .heavyRain: return "Heavy Downpour"
        case .thunderstorm: return "Electrical Storm"
        case .snowSleet: return "Snow & Wintry Mix"
        case .windy: return "Brisk High Winds"
        case .planetaryReference: return "Planetary Atmospheric Reference"
        case .offlineUnknown: return "Weather Status Unavailable"
        }
    }

    static func fromWMO(code: Int, isDay: Bool, windSpeedKmh: Double? = nil) -> WeatherConditionKind {
        switch code {
        case 0:
            if let wind = windSpeedKmh, wind >= 45 { return .windy }
            return isDay ? .clearDay : .clearNight
        case 1, 2:
            if let wind = windSpeedKmh, wind >= 50 { return .windy }
            return isDay ? .partlyCloudyDay : .partlyCloudyNight
        case 3:
            if let wind = windSpeedKmh, wind >= 55 { return .windy }
            return .overcast
        case 45, 48:
            return .fogMist
        case 51, 53, 55, 56, 57:
            return .drizzle
        case 61, 63, 66, 80, 81:
            return .rain
        case 65, 67, 82:
            return .heavyRain
        case 71, 73, 75, 77, 85, 86:
            return .snowSleet
        case 95, 96, 99:
            return .thunderstorm
        default:
            // Never present an unrecognized provider code as a real observation.
            return .offlineUnknown
        }
    }
}

struct HourlyForecastPoint: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let timestamp: Date
    let temperatureCelsius: Double
    let precipitationProbability: Int?
    let condition: WeatherConditionKind
}

struct DailyForecastPoint: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let date: Date
    let lowCelsius: Double
    let highCelsius: Double
    let precipitationProbability: Int?
    let condition: WeatherConditionKind
}

struct WeatherMetrics: Codable, Equatable, Sendable {
    var uvIndex: Double?
    var precipitationMm: Double?
    var windSpeedKmh: Double?
    var windDirectionDegrees: Double?
    var humidityPercent: Int?
    var feelsLikeCelsius: Double?
    var visibilityKm: Double?
    var pressureHpa: Double?
    var sunrise: Date?
    var sunset: Date?
    var airQualityIndex: Int?
    var airQualityCategory: String?
}

struct WeatherAdvisory: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let headline: String
    let summary: String
    let severity: String
    var detailsURL: String? = nil
}

struct WeatherSnapshot: Codable, Equatable, Sendable {
    let locationID: String
    let fetchedAt: Date
    let isDaytime: Bool
    let isReferenceData: Bool
    var isCachedOffline: Bool
    let temperatureCelsius: Double
    let highCelsius: Double?
    let lowCelsius: Double?
    let condition: WeatherConditionKind
    let paraphrasedSummary: String
    let hourly: [HourlyForecastPoint]
    let daily: [DailyForecastPoint]
    let metrics: WeatherMetrics
    let advisories: [WeatherAdvisory]
    let providerAttribution: String
    let providerLegalURL: String?
    let planetaryNotes: String?
    var licenseURL: String? = nil
    var utcOffsetSeconds: Int? = nil

    var locationTimeZone: TimeZone {
        utcOffsetSeconds.flatMap(TimeZone.init(secondsFromGMT:)) ?? .current
    }

    func upcomingHours(now: Date) -> [HourlyForecastPoint] {
        hourly.filter { $0.timestamp > now.addingTimeInterval(-3600) }
    }

    func upcomingDays(now: Date) -> [DailyForecastPoint] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = locationTimeZone
        let today = calendar.startOfDay(for: now)
        return daily.filter { $0.date >= today }
    }
}

enum ForecastTimeFormatter {
    static func string(from date: Date, template: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func isToday(_ date: Date, now: Date, timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.isDate(date, inSameDayAs: now)
    }
}

enum TemperatureFormatterHelper {
    static func converted(_ celsius: Double, unit: TemperatureUnit) -> Double {
        switch unit {
        case .celsius: return celsius
        case .fahrenheit: return (celsius * 9.0 / 5.0) + 32.0
        }
    }

    static func formatted(_ celsius: Double, unit: TemperatureUnit, includeUnit: Bool = true) -> String {
        let value = SafeNumber.roundedInt(converted(celsius, unit: unit))
        return includeUnit ? "\(value)\(unit.symbol)" : "\(value)°"
    }
}
