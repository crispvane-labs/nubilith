import SwiftUI

struct MainWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    @ObservedObject private var locationService = LocationService.shared

    let onToggleSettings: () -> Void
    let onOpenHelpTopic: (HelpTopic) -> Void

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(palette.border)

            HStack(spacing: 0) {
                LocationsSidebarView(
                    appState: appState,
                    locationService: locationService
                )

                Divider().overlay(palette.border)

                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 20) {
                        selectedLocationSummaryCard
                        dockSourceCard
                        appearanceQuickControls
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .sheet(isPresented: $appState.isAddLocationSheetPresented) {
            AddLocationSheet(appState: appState) {
                appState.isAddLocationSheetPresented = false
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Nubilith")
                    .font(MonochromeTypography.title)
                    .fixedSize(horizontal: false, vertical: true)
                Text("High-Contrast Monochrome Weather for macOS")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 16)

            MonochromeGearButton(
                isSettingsVisible: appState.isSettingsWindowVisible,
                action: onToggleSettings
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(palette.background)
    }

    private var selectedLocationSummaryCard: some View {
        let active = appState.selectedLocation
        let snapshot = appState.selectedWeatherSnapshot
        let errorText = appState.selectedWeatherError

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(active.displayTitle)
                        .font(MonochromeTypography.title)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(active.displaySubtitle)
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                MonochromeButton(
                    appState.isRefreshingWeather ? "Refreshing..." : "Refresh Weather",
                    isSelected: appState.isRefreshingWeather
                ) {
                    Task { await appState.refreshWeather(for: active) }
                }
                .disabled(appState.isRefreshingWeather)
            }

            Divider().overlay(palette.border)

            if let snapshot {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(TemperatureFormatterHelper.formatted(snapshot.temperatureCelsius, unit: appState.temperatureUnit))
                        .font(.system(size: 42, weight: .bold))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(snapshot.condition.summaryLabel)
                            .font(MonochromeTypography.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(snapshot.paraphrasedSummary)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let high = snapshot.highCelsius, let low = snapshot.lowCelsius {
                    Text("High \(TemperatureFormatterHelper.formatted(high, unit: appState.temperatureUnit))  •  Low \(TemperatureFormatterHelper.formatted(low, unit: appState.temperatureUnit))")
                        .font(MonochromeTypography.bodyBold)
                }

                if snapshot.isReferenceData, let notes = snapshot.planetaryNotes {
                    Text("Planetary Reference Notice: \(notes)")
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
                }

                if snapshot.isCachedOffline {
                    Text("Offline Cache Active: Showing last saved weather reading from \(snapshot.fetchedAt.formatted(date: .abbreviated, time: .shortened)).")
                        .font(MonochromeTypography.bodyBold)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Forecast points loaded: \(snapshot.hourly.count) hourly, \(snapshot.daily.count) daily  •  Updated \(snapshot.fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)

                Text(snapshot.providerAttribution)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("No weather data loaded yet for this location. Click Refresh Weather (or Refresh Current Location in the sidebar first if using Current Location).")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let errorText {
                Text(errorText)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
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

    private var dockSourceCard: some View {
        let dockSource = appState.dockSourceLocation
        let dockSnapshot = appState.dockSourceWeatherSnapshot

        return HStack(alignment: .center, spacing: 20) {
            if let previewImage = appState.currentDockPreviewImage {
                Image(nsImage: previewImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 92, height: 92)
                    .accessibilityLabel("Live static Dock weather icon preview")
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Pinned Static Dock Icon Source")
                    .font(MonochromeTypography.headline)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(dockSource.displayTitle) (\(dockSource.planet))")
                    .font(MonochromeTypography.bodyBold)
                    .fixedSize(horizontal: false, vertical: true)

                Text(
                    dockSnapshot.map {
                        "Active Static Icon: \($0.condition.summaryLabel) • \(TemperatureFormatterHelper.formatted($0.temperatureCelsius, unit: appState.temperatureUnit))"
                    } ?? "Active Static Icon: Waiting for pinned location weather reading."
                )
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

                MonochromeButton(
                    "Show Temperature on Static Dock Icon",
                    isSelected: appState.showDockTemperature
                ) {
                    appState.showDockTemperature.toggle()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .overlay(AlternatingDottedBorder(cornerRadius: 12, lineWidth: 2))
    }

    private var appearanceQuickControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Switch Light/Dark Modes")
                .font(MonochromeTypography.headline)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                ForEach(AppearanceMode.allCases) { mode in
                    MonochromeButton(
                        mode.title,
                        isSelected: appState.appearanceMode == mode
                    ) {
                        appState.appearanceMode = mode
                    }
                }
            }

            HStack(spacing: 12) {
                MonochromeButton(
                    appState.isSettingsWindowVisible ? "Hide Settings" : "Show Settings",
                    isSelected: appState.isSettingsWindowVisible
                ) {
                    onToggleSettings()
                }

                MonochromeButton("Features and Usage guide") {
                    onOpenHelpTopic(.featuresAndUsage)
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
