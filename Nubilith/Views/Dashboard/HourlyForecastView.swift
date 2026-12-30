import AppKit
import SwiftUI

struct HourlyForecastView: View {
    @Environment(\.colorScheme) private var colorScheme

    let hourly: [HourlyForecastPoint]
    let unit: TemperatureUnit

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private static let hourFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "ha"
        return df
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("24-Hour Outlook")
                .font(MonochromeTypography.headline)

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 12) {
                    ForEach(Array(hourly.enumerated()), id: \.element.id) { index, point in
                        VStack(spacing: 8) {
                            Text(index == 0 ? "Now" : Self.hourFormatter.string(from: point.timestamp))
                                .font(MonochromeTypography.bodyBold)
                                .lineLimit(1)

                            let glyph = DockIconRenderer.shared.renderIcon(
                                condition: point.condition,
                                temperatureText: nil,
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

                            Text(point.precipitationProbability > 0 ? "\(point.precipitationProbability)% rain" : "Dry")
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
