import SwiftUI

struct WeatherAdvisoryBannerView: View {
    @Environment(\.colorScheme) private var colorScheme
    let advisories: [WeatherAdvisory]

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Weather Advisories")
                .font(MonochromeTypography.headline)

            ForEach(advisories) { advisory in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(advisory.severity.uppercased()): \(advisory.headline)")
                        .font(MonochromeTypography.bodyBold)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(advisory.summary)
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }
}

struct MetricCardsGridView: View {
    @Environment(\.colorScheme) private var colorScheme

    let snapshot: WeatherSnapshot
    let unit: TemperatureUnit

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private struct MetricCardItem: Identifiable {
        let id: String
        let title: String
        let value: String
        let detail: String
    }

    private var cards: [MetricCardItem] {
        let m = snapshot.metrics

        if snapshot.isReferenceData {
            return [
                MetricCardItem(
                    id: "planet-temp",
                    title: "Mean Temperature",
                    value: TemperatureFormatterHelper.formatted(snapshot.temperatureCelsius, unit: unit),
                    detail: "NASA Planetary Fact Sheet reference value"
                ),
                MetricCardItem(
                    id: "planet-wind",
                    title: "Typical Winds",
                    value: m.windSpeedKmh.map { "\(SafeNumber.roundedInt($0)) km/h" } ?? "Unavailable",
                    detail: "Upper cloud-top or surface wind reference"
                ),
                MetricCardItem(
                    id: "planet-pressure",
                    title: "Atmospheric Pressure",
                    value: m.pressureHpa.map { String(format: "%.1f hPa", $0) } ?? "Unavailable",
                    detail: "Reference surface or 1-bar cloud level"
                ),
                MetricCardItem(
                    id: "planet-atmo",
                    title: "Atmosphere",
                    value: m.airQualityCategory ?? "Reference",
                    detail: "Public-domain planetary composition summary"
                )
            ]
        }

        return [
            MetricCardItem(
                id: "uv",
                title: "UV Index",
                value: m.uvIndex.map { String(format: "%.1f", $0) } ?? "—",
                detail: uvNote(m.uvIndex)
            ),
            MetricCardItem(
                id: "precip",
                title: "Precipitation",
                value: m.precipitationMm.map { String(format: "%.1f mm", $0) } ?? "0.0 mm",
                detail: (m.precipitationMm ?? 0) > 0 ? "Active moisture measured now" : "No rainfall measured right now"
            ),
            MetricCardItem(
                id: "wind",
                title: "Wind",
                value: m.windSpeedKmh.map { "\(SafeNumber.roundedInt($0)) km/h" } ?? "—",
                detail: windDirectionNote(m.windDirectionDegrees)
            ),
            MetricCardItem(
                id: "humidity",
                title: "Humidity",
                value: m.humidityPercent.map { "\($0)%" } ?? "—",
                detail: humidityNote(m.humidityPercent)
            ),
            MetricCardItem(
                id: "feels",
                title: "Feels Like",
                value: m.feelsLikeCelsius.map { TemperatureFormatterHelper.formatted($0, unit: unit) } ?? "—",
                detail: feelsLikeNote(actual: snapshot.temperatureCelsius, feelsLike: m.feelsLikeCelsius)
            ),
            MetricCardItem(
                id: "visibility",
                title: "Visibility",
                value: m.visibilityKm.map { String(format: "%.1f km", $0) } ?? "—",
                detail: visibilityNote(m.visibilityKm)
            ),
            MetricCardItem(
                id: "pressure",
                title: "Barometric Pressure",
                value: m.pressureHpa.map { "\(SafeNumber.roundedInt($0)) hPa" } ?? "—",
                detail: pressureNote(m.pressureHpa)
            ),
            MetricCardItem(
                id: "sun",
                title: "Sunrise & Sunset",
                value: sunTimesValue(sunrise: m.sunrise, sunset: m.sunset, timeZone: snapshot.locationTimeZone),
                detail: "Local daylight window"
            ),
            MetricCardItem(
                id: "aqi",
                title: "Air Quality",
                value: m.airQualityIndex.map { "AQI \($0)" } ?? "Unavailable",
                detail: m.airQualityCategory ?? "Not reported by current provider"
            )
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(snapshot.isReferenceData ? "Planetary Atmospheric Reference Metrics" : "Detailed Conditions")
                .font(MonochromeTypography.headline)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 210), spacing: 14)],
                spacing: 14
            ) {
                ForEach(cards) { card in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(card.title)
                            .font(MonochromeTypography.bodyBold)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(card.value)
                            .font(.system(size: 24, weight: .bold))
                            .fixedSize(horizontal: false, vertical: true)

                        Text(card.detail)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
                    .background(palette.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )
                }
            }
        }
        .foregroundStyle(palette.foreground)
    }

    // MARK: - Original Paraphrased Metric Notes

    private func uvNote(_ uv: Double?) -> String {
        guard let uv else { return "UV reading unavailable" }
        switch uv {
        case ..<3: return "Low sun exposure risk"
        case 3..<6: return "Moderate — shade advised at midday"
        case 6..<8: return "High — sun protection recommended"
        case 8..<11: return "Very high — minimize direct sun"
        default: return "Extreme — avoid midday sun"
        }
    }

    private func windDirectionNote(_ degrees: Double?) -> String {
        guard let degrees, degrees.isFinite else { return "Direction unavailable" }
        let compass = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = SafeNumber.roundedInt(floor((normalized + 11.25) / 22.5)) % 16
        return "Blowing from \(compass[max(0, index)]) (\(SafeNumber.roundedInt(normalized))°)"
    }

    private func humidityNote(_ humidity: Int?) -> String {
        guard let humidity else { return "Humidity unavailable" }
        switch humidity {
        case ..<35: return "Dry air conditions"
        case 35...65: return "Balanced comfort range"
        default: return "Humid air conditions"
        }
    }

    private func feelsLikeNote(actual: Double, feelsLike: Double?) -> String {
        guard let feelsLike else { return "Apparent temperature unavailable" }
        let diff = feelsLike - actual
        if diff >= 2.0 { return "Feels warmer than thermometer reading" }
        if diff <= -2.0 { return "Wind or air makes it feel cooler" }
        return "Close to actual air temperature"
    }

    private func visibilityNote(_ km: Double?) -> String {
        guard let km else { return "Visibility unavailable" }
        if km >= 10 { return "Clear, unobstructed horizon" }
        if km >= 4 { return "Moderate clarity" }
        return "Reduced visibility ahead"
    }

    private func pressureNote(_ hpa: Double?) -> String {
        guard let hpa else { return "Pressure unavailable" }
        if hpa < 1005 { return "Lower pressure system" }
        if hpa > 1020 { return "High pressure stability" }
        return "Standard sea-level range"
    }

    private func sunTimesValue(sunrise: Date?, sunset: Date?, timeZone: TimeZone) -> String {
        let up = sunrise.map { ForecastTimeFormatter.string(from: $0, template: "jm", timeZone: timeZone) } ?? "—"
        let down = sunset.map { ForecastTimeFormatter.string(from: $0, template: "jm", timeZone: timeZone) } ?? "—"
        return "\(up) / \(down)"
    }
}
