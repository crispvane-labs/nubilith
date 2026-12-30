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
    let relativeHumidity2m: Int?
    let apparentTemperature: Double?
    let isDay: Int?
    let precipitation: Double?
    let weatherCode: Int
    let surfacePressure: Double?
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
        case surfacePressure = "surface_pressure"
        case windSpeed10m = "wind_speed_10m"
        case windDirection10m = "wind_direction_10m"
    }
}

private struct OpenMeteoHourly: Decodable {
    let time: [String]
    let temperature2m: [Double]
    let precipitationProbability: [Int?]?
    let weatherCode: [Int]
    let isDay: [Int]?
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
    let weatherCode: [Int]
    let temperature2mMax: [Double]
    let temperature2mMin: [Double]
    let sunrise: [String]?
    let sunset: [String]?
    let uvIndexMax: [Double?]?
    let precipitationProbabilityMax: [Int?]?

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
    let usAqi: Int?

    enum CodingKeys: String, CodingKey {
        case usAqi = "us_aqi"
    }
}

struct OpenMeteoProvider: WeatherDataProvider {
    let providerName: String = "Open-Meteo"

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 15
        return URLSession(configuration: config)
    }()

    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot {
        guard let lat = location.latitude, let lon = location.longitude else {
            throw WeatherProviderError.missingCoordinates
        }

        async let forecastTask = fetchForecast(lat: lat, lon: lon)
        async let aqiTask = fetchAirQuality(lat: lat, lon: lon)

        let forecast = try await forecastTask
        let aqi = await aqiTask

        guard let current = forecast.current else {
            throw WeatherProviderError.decodingFailure("Missing current weather section")
        }

        let isDay = (current.isDay ?? 1) == 1
        let clampedTemp = clamp(current.temperature2m, min: -100, max: 70)
        let condition = WeatherConditionKind.fromWMO(
            code: current.weatherCode,
            isDay: isDay,
            windSpeedKmh: current.windSpeed10m
        )

        let utcOffset = forecast.utcOffsetSeconds ?? 0
        let nowDate = Date()

        // Parse hourly (next 24 hours)
        var hourlyPoints: [HourlyForecastPoint] = []
        var currentVisibilityKm: Double?
        var currentUV: Double?

        if let hourly = forecast.hourly {
            let count = min(hourly.time.count, hourly.temperature2m.count, hourly.weatherCode.count)
            for idx in 0..<count {
                guard let dt = parseLocalDateTime(hourly.time[idx], utcOffsetSeconds: utcOffset) else { continue }
                if dt >= nowDate.addingTimeInterval(-3600) && hourlyPoints.count < 24 {
                    if currentVisibilityKm == nil, let visList = hourly.visibility, idx < visList.count, let meters = visList[idx] {
                        currentVisibilityKm = max(0, meters / 1000.0)
                    }
                    if currentUV == nil, let uvList = hourly.uvIndex, idx < uvList.count, let uvVal = uvList[idx] {
                        currentUV = clamp(uvVal, min: 0, max: 20)
                    }
                    let hrIsDay = (hourly.isDay != nil && idx < hourly.isDay!.count) ? (hourly.isDay![idx] == 1) : isDay
                    let precipProb = (hourly.precipitationProbability != nil && idx < hourly.precipitationProbability!.count)
                        ? (hourly.precipitationProbability![idx] ?? 0) : 0
                    hourlyPoints.append(
                        HourlyForecastPoint(
                            id: hourly.time[idx],
                            timestamp: dt,
                            temperatureCelsius: clamp(hourly.temperature2m[idx], min: -100, max: 70),
                            precipitationProbability: max(0, min(100, precipProb)),
                            condition: WeatherConditionKind.fromWMO(code: hourly.weatherCode[idx], isDay: hrIsDay)
                        )
                    )
                }
            }
        }

        // Parse daily (up to 10 days)
        var dailyPoints: [DailyForecastPoint] = []
        var todaySunrise: Date?
        var todaySunset: Date?

        if let daily = forecast.daily {
            let count = min(daily.time.count, daily.weatherCode.count, daily.temperature2mMax.count, daily.temperature2mMin.count)
            for idx in 0..<min(count, 10) {
                guard let dayDate = parseLocalDate(daily.time[idx], utcOffsetSeconds: utcOffset) else { continue }
                if idx == 0 {
                    if let srList = daily.sunrise, !srList.isEmpty {
                        todaySunrise = parseLocalDateTime(srList[0], utcOffsetSeconds: utcOffset)
                    }
                    if let ssList = daily.sunset, !ssList.isEmpty {
                        todaySunset = parseLocalDateTime(ssList[0], utcOffsetSeconds: utcOffset)
                    }
                    if currentUV == nil, let uvList = daily.uvIndexMax, !uvList.isEmpty, let uvMax = uvList[0] {
                        currentUV = clamp(uvMax, min: 0, max: 20)
                    }
                }
                let precipProb = (daily.precipitationProbabilityMax != nil && idx < daily.precipitationProbabilityMax!.count)
                    ? (daily.precipitationProbabilityMax![idx] ?? 0) : 0
                dailyPoints.append(
                    DailyForecastPoint(
                        id: daily.time[idx],
                        date: dayDate,
                        lowCelsius: clamp(daily.temperature2mMin[idx], min: -100, max: 70),
                        highCelsius: clamp(daily.temperature2mMax[idx], min: -100, max: 70),
                        precipitationProbability: max(0, min(100, precipProb)),
                        condition: WeatherConditionKind.fromWMO(code: daily.weatherCode[idx], isDay: true)
                    )
                )
            }
        }

        let metrics = WeatherMetrics(
            uvIndex: currentUV,
            precipitationMm: current.precipitation.map { max(0, $0) },
            windSpeedKmh: current.windSpeed10m.map { max(0, $0) },
            windDirectionDegrees: current.windDirection10m,
            humidityPercent: current.relativeHumidity2m.map { max(0, min(100, $0)) },
            feelsLikeCelsius: current.apparentTemperature.map { clamp($0, min: -100, max: 75) },
            visibilityKm: currentVisibilityKm,
            pressureHpa: current.surfacePressure.map { clamp($0, min: 800, max: 1100) },
            sunrise: todaySunrise,
            sunset: todaySunset,
            airQualityIndex: aqi,
            airQualityCategory: aqi.map(aqiLabel(for:))
        )

        let summary = buildParaphrasedSummary(condition: condition, metrics: metrics, dailyToday: dailyPoints.first)

        return WeatherSnapshot(
            locationID: location.id,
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
            providerAttribution: "Weather data by Open-Meteo.com (CC BY 4.0 — Non-Commercial)",
            providerLegalURL: "https://open-meteo.com/",
            planetaryNotes: nil
        )
    }

    private func fetchForecast(lat: Double, lon: Double) async throws -> OpenMeteoForecastResponse {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", lon)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,is_day,visibility,uv_index"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max"),
            URLQueryItem(name: "forecast_days", value: "10"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            throw WeatherProviderError.networkFailure("Invalid forecast URL")
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await Self.session.data(from: url)
        } catch {
            throw WeatherProviderError.networkFailure(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw WeatherProviderError.networkFailure("HTTP \(http.statusCode)")
        }

        do {
            return try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
        } catch {
            throw WeatherProviderError.decodingFailure(error.localizedDescription)
        }
    }

    private func fetchAirQuality(lat: Double, lon: Double) async -> Int? {
        var components = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", lon)),
            URLQueryItem(name: "current", value: "us_aqi")
        ]
        guard let url = components?.url,
              let (data, response) = try? await Self.session.data(from: url),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(OpenMeteoAirQualityResponse.self, from: data),
              let aqi = decoded.current?.usAqi else {
            return nil
        }
        return max(0, min(500, aqi))
    }

    private func parseLocalDateTime(_ raw: String, utcOffsetSeconds: Int) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: utcOffsetSeconds)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter.date(from: raw)
    }

    private func parseLocalDate(_ raw: String, utcOffsetSeconds: Int) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: utcOffsetSeconds)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: raw)
    }

    private func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.max(min, Swift.min(max, value))
    }

    private func aqiLabel(for aqi: Int) -> String {
        switch aqi {
        case 0...50: return "Good"
        case 51...100: return "Moderate"
        case 101...150: return "Sensitive Groups"
        case 151...200: return "Unhealthy"
        case 201...300: return "Very Unhealthy"
        default: return "Hazardous"
        }
    }

    private func buildParaphrasedSummary(
        condition: WeatherConditionKind,
        metrics: WeatherMetrics,
        dailyToday: DailyForecastPoint?
    ) -> String {
        var segments = [condition.summaryLabel]
        if let wind = metrics.windSpeedKmh {
            segments.append("winds near \(Int(wind.rounded())) km/h")
        }
        if let precip = dailyToday?.precipitationProbability, precip > 15 {
            segments.append("\(precip)% chance of rain today")
        }
        return segments.joined(separator: " • ")
    }
}
