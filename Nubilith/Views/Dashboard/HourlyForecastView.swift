import AppKit
import SwiftUI

struct HourlyForecastView: View {
    @Environment(\.colorScheme) private var colorScheme

    let hourly: [HourlyForecastPoint]
    let unit: TemperatureUnit
    let timeZone: TimeZone
    let now: Date

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private func hourLabel(for point: HourlyForecastPoint) -> String {
        point.timestamp <= now
            ? "Now"
            : ForecastTimeFormatter.string(from: point.timestamp, template: "j", timeZone: timeZone)
    }

    private func precipitationLabel(for point: HourlyForecastPoint) -> String {
        guard let chance = point.precipitationProbability else { return "—" }
        return chance > 0 ? "\(chance)% wet" : "Dry"
    }

    private func spokenPrecipitation(for point: HourlyForecastPoint) -> String {
        point.precipitationProbability.map { "\($0)% chance of precipitation" } ?? "precipitation chance not reported"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("24-Hour Outlook")
                .font(MonochromeTypography.headline)

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 12) {
                    ForEach(hourly) { point in
                        VStack(spacing: 8) {
                            Text(hourLabel(for: point))
                                .font(MonochromeTypography.bodyBold)
                                .lineLimit(1)

                            let glyph = DockIconRenderer.shared.renderIcon(
                                condition: point.condition,
                                isDark: colorScheme == .dark,
                                pixelSize: 96
                            )
                            Image(nsImage: glyph)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 44, height: 44)
                                .accessibilityLabel(point.condition.summaryLabel)

                            Text(TemperatureFormatterHelper.formatted(point.temperatureCelsius, unit: unit, includeUnit: false))
                                .font(MonochromeTypography.bodyBold)

                            Text(precipitationLabel(for: point))
                                .font(MonochromeTypography.body)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(minWidth: 100)
                        .background(palette.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(palette.border, lineWidth: 1.5)
                        )
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            "\(hourLabel(for: point)), \(point.condition.summaryLabel), \(TemperatureFormatterHelper.formatted(point.temperatureCelsius, unit: unit)), \(spokenPrecipitation(for: point))"
                        )
                    }
                }
                .padding(.vertical, 2)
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
