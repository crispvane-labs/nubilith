import AppKit
import SwiftUI

struct DailyForecastView: View {
    @Environment(\.colorScheme) private var colorScheme

    let daily: [DailyForecastPoint]
    let unit: TemperatureUnit
    let timeZone: TimeZone
    let now: Date

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private func dayLabel(for day: DailyForecastPoint) -> String {
        ForecastTimeFormatter.isToday(day.date, now: now, timeZone: timeZone)
            ? "Today"
            : ForecastTimeFormatter.string(from: day.date, template: "EEEdMMM", timeZone: timeZone)
    }

    private func precipitationLabel(for day: DailyForecastPoint) -> String {
        day.precipitationProbability.map { "\($0)%" } ?? "—"
    }

    private func spokenSummary(for day: DailyForecastPoint) -> String {
        let chance = day.precipitationProbability.map { "\($0)% chance of precipitation" } ?? "precipitation chance not reported"
        let low = TemperatureFormatterHelper.formatted(day.lowCelsius, unit: unit)
        let high = TemperatureFormatterHelper.formatted(day.highCelsius, unit: unit)
        return "\(dayLabel(for: day)), \(day.condition.summaryLabel), \(chance), low \(low), high \(high)"
    }

    private var globalMinCelsius: Double {
        daily.map(\.lowCelsius).min() ?? 0
    }

    private var globalMaxCelsius: Double {
        daily.map(\.highCelsius).max() ?? 30
    }

    @ViewBuilder
    private func conditionPart(for day: DailyForecastPoint) -> some View {
        Text(dayLabel(for: day))
            .font(MonochromeTypography.bodyBold)
            .frame(width: 124, alignment: .leading)

        Image(nsImage: DockIconRenderer.shared.renderIcon(
            condition: day.condition,
            isDark: colorScheme == .dark,
            pixelSize: 88
        ))
        .resizable()
        .interpolation(.high)
        .frame(width: 38, height: 38)

        Text(precipitationLabel(for: day))
            .font(MonochromeTypography.body)
            .frame(width: 52, alignment: .trailing)
    }

    @ViewBuilder
    private func temperaturePart(for day: DailyForecastPoint) -> some View {
        Text(TemperatureFormatterHelper.formatted(day.lowCelsius, unit: unit, includeUnit: false))
            .font(MonochromeTypography.body)
            .frame(width: 48, alignment: .trailing)

        MonochromeTemperatureBar(
            low: day.lowCelsius,
            high: day.highCelsius,
            globalMin: globalMinCelsius,
            globalMax: globalMaxCelsius,
            palette: palette
        )
        .frame(minWidth: 90, maxWidth: .infinity, minHeight: 14, maxHeight: 14)

        Text(TemperatureFormatterHelper.formatted(day.highCelsius, unit: unit, includeUnit: false))
            .font(MonochromeTypography.bodyBold)
            .frame(width: 48, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("10-Day Forecast")
                .font(MonochromeTypography.headline)

            VStack(spacing: 10) {
                ForEach(Array(daily.enumerated()), id: \.element.id) { index, day in
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) {
                            conditionPart(for: day)
                            temperaturePart(for: day)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 14) { conditionPart(for: day) }
                            HStack(spacing: 14) { temperaturePart(for: day) }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spokenSummary(for: day))
                    .padding(.vertical, 6)

                    if index < daily.count - 1 {
                        Divider().overlay(palette.border)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }
}

private struct MonochromeTemperatureBar: View {
    let low: Double
    let high: Double
    let globalMin: Double
    let globalMax: Double
    let palette: MonochromePalette

    var body: some View {
        GeometryReader { proxy in
            let span = max(globalMax - globalMin, 1.0)
            let startFraction = CGFloat(max(0, min(1, (low - globalMin) / span)))
            let endFraction = CGFloat(max(startFraction, min(1, (high - globalMin) / span)))
            let totalWidth = proxy.size.width
            let barX = totalWidth * startFraction
            let barWidth = max(10, totalWidth * (endFraction - startFraction))

            ZStack(alignment: .leading) {
                Capsule()
                    .stroke(palette.border, lineWidth: 1.5)
                    .background(Capsule().fill(palette.background))

                Capsule()
                    .fill(palette.foreground)
                    .frame(width: barWidth)
                    .offset(x: barX)
            }
        }
    }
}
