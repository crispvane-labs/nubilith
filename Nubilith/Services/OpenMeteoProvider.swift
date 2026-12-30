import Foundation

private struct OpenMeteoForecastResponse: Decodable {
    let utcOffsetSeconds: Int?
    let current: OpenMeteoCurrent?
    let hourly: OpenMeteoHourly?
    let daily: OpenMeteoDaily?

    enum CodingKeys: String, CodingKey {
        case utcOffsetSeconds = "utc_offset_seconds"
        case current, hourly, daily
    }
}

private struct OpenMeteoCurrent: Decodable {
    let time: String
    let temperature2m: Double
    let relativeHumidity2m: Double?
    let apparentTemperature: Double?
    let isDay: Int?
    let precipitation: Double?
    let weatherCode: Int?
    let pressureMsl: Double?
    let windSpeed10m: Double?
    let windDirection10m: Double?

    enum CodingKeys: String, CodingKey {
        case time
        case temperature2m = "temperature_2m"
        case relativeHumidity2m = "relative_humidity_2m"
        case apparentTemperature = "apparent_temperature"
        case isDay = "is_day"
        case precipitation
        case weatherCode = "weather_code"
        case pressureMsl = "pressure_msl"
        case windSpeed10m = "wind_speed_10m"
        case windDirection10m = "wind_direction_10m"
    }
}

private struct OpenMeteoHourly: Decodable {
    let time: [String]
    let temperature2m: [Double?]
    let precipitationProbability: [Double?]?
    let weatherCode: [Int?]
    let isDay: [Int?]?
    let visibility: [Double?]?
    let uvIndex: [Double?]?

    enum CodingKeys: String, CodingKey {
        case time
        case temperature2m = "temperature_2m"
        case precipitationProbability = "precipitation_probability"
        case weatherCode = "weather_code"
        case isDay = "is_day"
        case visibility
        case uvIndex = "uv_index"
    }
}

private struct OpenMeteoDaily: Decodable {
    let time: [String]
    let weatherCode: [Int?]
    let temperature2mMax: [Double?]
    let temperature2mMin: [Double?]
    let sunrise: [String?]?
    let sunset: [String?]?
    let uvIndexMax: [Double?]?
    let precipitationProbabilityMax: [Double?]?

    enum CodingKeys: String, CodingKey {
        case time
        case weatherCode = "weather_code"
        case temperature2mMax = "temperature_2m_max"
        case temperature2mMin = "temperature_2m_min"
        case sunrise, sunset
        case uvIndexMax = "uv_index_max"
        case precipitationProbabilityMax = "precipitation_probability_max"
    }
}

private struct OpenMeteoAirQualityResponse: Decodable {
    let current: OpenMeteoAirQualityCurrent?
}

private struct OpenMeteoAirQualityCurrent: Decodable {
    let usAqi: Double?

    enum CodingKeys: String, CodingKey {
        case usAqi = "us_aqi"
    }
}

struct OpenMeteoProvider: WeatherDataProvider {
    let providerName: String = "Open-Meteo"

    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot {
        guard let lat = location.latitude, let lon = location.longitude else {
            throw WeatherProviderError.missingCoordinates
        }
        guard SafeNumber.validCoordinates(latitude: lat, longitude: lon) else {
            throw WeatherProviderError.invalidCoordinates
        }

        async let forecastTask = fetchForecast(lat: lat, lon: lon)
        async let aqiTask = fetchAirQuality(lat: lat, lon: lon)

        let forecastData = try await forecastTask
        let aqi = await aqiTask
        return try Self.makeSnapshot(from: forecastData, airQualityIndex: aqi, locationID: location.id, now: Date())
    }

    /// Two decimals (~1 km) avoids sending precise device coordinates.
    static func coarseCoordinate(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func makeSnapshot(
        from data: Data,
        airQualityIndex aqi: Int?,
        locationID: String,
        now nowDate: Date
    ) throws -> WeatherSnapshot {
        let forecast: OpenMeteoForecastResponse
        do {
            forecast = try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
        } catch {
            throw WeatherProviderError.decodingFailure("Unexpected data format")
        }

        guard let current = forecast.current else {
            throw WeatherProviderError.decodingFailure("Missing current weather section")
        }

        let isDay = (current.isDay ?? 1) == 1
        let clampedTemp = SafeNumber.clamp(current.temperature2m, min: -100, max: 70)
        let condition = current.weatherCode.map {
            WeatherConditionKind.fromWMO(code: $0, isDay: isDay, windSpeedKmh: current.windSpeed10m)
        } ?? .offlineUnknown

        let utcOffset = max(-64_800, min(64_800, forecast.utcOffsetSeconds ?? 0))

        var hourlyPoints: [HourlyForecastPoint] = []
        var currentVisibilityKm: Double?
        var currentUV: Double?

        if let hourly = forecast.hourly {
            let count = min(hourly.time.count, hourly.temperature2m.count, hourly.weatherCode.count)
            for idx in 0..<count {
                guard let dt = parseLocalDateTime(hourly.time[idx], utcOffsetSeconds: utcOffset) else { continue }
                if dt > nowDate.addingTimeInterval(-3600) && hourlyPoints.count < 24 {
                    guard let temperature = hourly.temperature2m[idx] else { continue }
                    if currentVisibilityKm == nil, let visList = hourly.visibility, idx < visList.count, let meters = visList[idx] {
                        currentVisibilityKm = SafeNumber.clamp(meters / 1000.0, min: 0, max: 200)
                    }
                    if currentUV == nil, let uvList = hourly.uvIndex, idx < uvList.count, let uvVal = uvList[idx] {
                        currentUV = SafeNumber.clamp(uvVal, min: 0, max: 20)
                    }
                    let hrIsDay = value(at: idx, in: hourly.isDay).map { $0 == 1 } ?? isDay
                    hourlyPoints.append(
                        HourlyForecastPoint(
                            id: hourly.time[idx],
                            timestamp: dt,
                            temperatureCelsius: SafeNumber.clamp(temperature, min: -100, max: 70),
                            precipitationProbability: percent(value(at: idx, in: hourly.precipitationProbability)),
                            condition: hourly.weatherCode[idx].map { WeatherConditionKind.fromWMO(code: $0, isDay: hrIsDay) } ?? .offlineUnknown
                        )
                    )
                }
            }
        }

        var dailyPoints: [DailyForecastPoint] = []
        var todaySunrise: Date?
        var todaySunset: Date?

        if let daily = forecast.daily {
            let count = min(daily.time.count, daily.weatherCode.count, daily.temperature2mMax.count, daily.temperature2mMin.count)
            for idx in 0..<min(count, 10) {
                guard let dayDate = parseLocalDate(daily.time[idx], utcOffsetSeconds: utcOffset) else { continue }
                if idx == 0 {
                    todaySunrise = value(at: 0, in: daily.sunrise)
                        .flatMap { parseLocalDateTime($0, utcOffsetSeconds: utcOffset) }
                    todaySunset = value(at: 0, in: daily.sunset)
                        .flatMap { parseLocalDateTime($0, utcOffsetSeconds: utcOffset) }
                    if currentUV == nil, let uvList = daily.uvIndexMax, !uvList.isEmpty, let uvMax = uvList[0] {
                        currentUV = SafeNumber.clamp(uvMax, min: 0, max: 20)
                    }
                }
                guard let low = daily.temperature2mMin[idx], let high = daily.temperature2mMax[idx] else { continue }
                dailyPoints.append(
                    DailyForecastPoint(
                        id: daily.time[idx],
                        date: dayDate,
                        lowCelsius: SafeNumber.clamp(low, min: -100, max: 70),
                        highCelsius: SafeNumber.clamp(high, min: -100, max: 70),
                        precipitationProbability: percent(value(at: idx, in: daily.precipitationProbabilityMax)),
                        condition: daily.weatherCode[idx].map { WeatherConditionKind.fromWMO(code: $0, isDay: true) } ?? .offlineUnknown
                    )
                )
            }
        }

        let metrics = WeatherMetrics(
            uvIndex: currentUV,
            precipitationMm: current.precipitation.map { SafeNumber.clamp($0, min: 0, max: 500) },
            windSpeedKmh: current.windSpeed10m.map { SafeNumber.clamp($0, min: 0, max: 500) },
            windDirectionDegrees: current.windDirection10m.map {
                SafeNumber.clamp(($0.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360), min: 0, max: 360)
            },
            humidityPercent: percent(current.relativeHumidity2m),
            feelsLikeCelsius: current.apparentTemperature.map { SafeNumber.clamp($0, min: -100, max: 75) },
            visibilityKm: currentVisibilityKm,
            pressureHpa: current.pressureMsl.map { SafeNumber.clamp($0, min: 850, max: 1100) },
            sunrise: todaySunrise,
            sunset: todaySunset,
            airQualityIndex: aqi,
            airQualityCategory: aqi.map(aqiLabel(for:))
        )

        let summary = buildParaphrasedSummary(condition: condition, metrics: metrics, dailyToday: dailyPoints.first)

        return WeatherSnapshot(
            locationID: locationID,
            fetchedAt: nowDate,
            isDaytime: isDay,
            isReferenceData: false,
            isCachedOffline: false,
            temperatureCelsius: clampedTemp,
            highCelsius: dailyPoints.first?.highCelsius,
            lowCelsius: dailyPoints.first?.lowCelsius,
            condition: condition,
            paraphrasedSummary: summary,
            hourly: hourlyPoints,
            daily: dailyPoints,
            metrics: metrics,
            advisories: [],
            providerAttribution: "Weather data by Open-Meteo.com (CC BY 4.0; API terms apply)",
            providerLegalURL: "https://open-meteo.com/",
            planetaryNotes: nil,
            licenseURL: "https://creativecommons.org/licenses/by/4.0/",
            utcOffsetSeconds: utcOffset
        )
    }

    private func fetchForecast(lat: Double, lon: Double) async throws -> Data {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: Self.coarseCoordinate(lat)),
            URLQueryItem(name: "longitude", value: Self.coarseCoordinate(lon)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,pressure_msl,wind_speed_10m,wind_direction_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,is_day,visibility,uv_index"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max"),
            URLQueryItem(name: "forecast_days", value: "10"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            throw WeatherProviderError.networkFailure("Invalid forecast URL")
        }
        do {
            return try await SecureHTTPClient.shared.get(url)
        } catch {
            throw WeatherProviderError.networkFailure(error.localizedDescription)
        }
    }

    private func fetchAirQuality(lat: Double, lon: Double) async -> Int? {
        var components = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: Self.coarseCoordinate(lat)),
            URLQueryItem(name: "longitude", value: Self.coarseCoordinate(lon)),
            URLQueryItem(name: "current", value: "us_aqi")
        ]
        guard let url = components?.url,
              let data = try? await SecureHTTPClient.shared.get(url),
              let decoded = try? JSONDecoder().decode(OpenMeteoAirQualityResponse.self, from: data),
              let aqi = decoded.current?.usAqi else {
            return nil
        }
        return SafeNumber.roundedInt(SafeNumber.clamp(aqi, min: 0, max: 500))
    }

    private static func value<T>(at index: Int, in list: [T?]?) -> T? {
        guard let list, list.indices.contains(index) else { return nil }
        return list[index]
    }

    private static func percent(_ raw: Double?) -> Int? {
        raw.map { SafeNumber.roundedInt(SafeNumber.clamp($0, min: 0, max: 100)) }
    }

    private static func parseLocalDateTime(_ raw: String, utcOffsetSeconds: Int) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: utcOffsetSeconds)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter.date(from: raw)
    }

    private static func parseLocalDate(_ raw: String, utcOffsetSeconds: Int) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: utcOffsetSeconds)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: raw)
    }

    private static func aqiLabel(for aqi: Int) -> String {
        switch aqi {
        case 0...50: return "Good"
        case 51...100: return "Moderate"
        case 101...150: return "Sensitive Groups"
        case 151...200: return "Unhealthy"
        case 201...300: return "Very Unhealthy"
        default: return "Hazardous"
        }
    }

    private static func buildParaphrasedSummary(
        condition: WeatherConditionKind,
        metrics: WeatherMetrics,
        dailyToday: DailyForecastPoint?
    ) -> String {
        var segments = [condition.summaryLabel]
        if let wind = metrics.windSpeedKmh {
            segments.append("winds near \(SafeNumber.roundedInt(wind)) km/h")
        }
        if let precip = dailyToday?.precipitationProbability, precip > 15 {
            segments.append("\(precip)% chance of precipitation today")
        }
        return segments.joined(separator: " • ")
    }
}
