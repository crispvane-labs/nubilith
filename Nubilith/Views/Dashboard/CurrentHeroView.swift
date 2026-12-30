import AppKit
import SwiftUI

struct CurrentHeroView: View {
    @Environment(\.colorScheme) private var colorScheme

    let location: SavedLocation
    let snapshot: WeatherSnapshot?
    let errorMessage: String?
    let unit: TemperatureUnit
    let isRefreshing: Bool
    let onRefresh: () -> Void

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(location.displayTitle)
                        .font(MonochromeTypography.title)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(location.displaySubtitle)
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                MonochromeButton(
                    isRefreshing ? "Refreshing..." : "Refresh Weather",
                    isSelected: isRefreshing
                ) {
                    onRefresh()
                }
                .disabled(isRefreshing)
            }

            Divider().overlay(palette.border)

            if let snapshot {
                HStack(alignment: .center, spacing: 20) {
                    let heroArt = DockIconRenderer.shared.renderIcon(
                        condition: snapshot.condition,
                        isDark: colorScheme == .dark,
                        pixelSize: 224
                    )
                    Image(nsImage: heroArt)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 96, height: 96)
                        .accessibilityLabel(snapshot.condition.summaryLabel)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(TemperatureFormatterHelper.formatted(snapshot.temperatureCelsius, unit: unit))
                            .font(.system(size: 46, weight: .bold))
                        Text(snapshot.condition.summaryLabel)
                            .font(MonochromeTypography.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(snapshot.paraphrasedSummary)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let high = snapshot.highCelsius, let low = snapshot.lowCelsius {
                    Text("Day High \(TemperatureFormatterHelper.formatted(high, unit: unit))  •  Day Low \(TemperatureFormatterHelper.formatted(low, unit: unit))")
                        .font(MonochromeTypography.bodyBold)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if snapshot.isReferenceData, let notes = snapshot.planetaryNotes {
                    Text("Planetary Reference Data (Not Live Earth Telemetry): \(notes)")
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
                }

                if snapshot.isCachedOffline {
                    Text("Offline Cache Active: Showing last saved reading from \(snapshot.fetchedAt.formatted(date: .abbreviated, time: .shortened)).")
                        .font(MonochromeTypography.bodyBold)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 12) {
                    Text("Updated \(snapshot.fetchedAt.formatted(date: .omitted, time: .shortened))")
                        .font(MonochromeTypography.body)
                    Text("•")
                        .font(MonochromeTypography.body)
                    if let legal = snapshot.providerLegalURL, let url = URL(string: legal) {
                        Link(snapshot.providerAttribution, destination: url)
                            .font(MonochromeTypography.body)
                            .foregroundStyle(palette.foreground)
                            .underline()
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(snapshot.providerAttribution)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let lic = snapshot.licenseURL, let licURL = URL(string: lic) {
                        Link("CC BY 4.0", destination: licURL)
                            .font(MonochromeTypography.body)
                            .foregroundStyle(palette.foreground)
                            .underline()
                    }
                }
            } else {
                Text("No weather data loaded yet for this location. Click Refresh Weather (or Refresh Current Location in the sidebar first if using Current Location).")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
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
