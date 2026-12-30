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
                        if let snapshot = appState.selectedWeatherSnapshot, !snapshot.advisories.isEmpty {
                            WeatherAdvisoryBannerView(advisories: snapshot.advisories)
                        }

                        CurrentHeroView(
                            location: appState.selectedLocation,
                            snapshot: appState.selectedWeatherSnapshot,
                            errorMessage: appState.selectedWeatherError,
                            unit: appState.temperatureUnit,
                            isRefreshing: appState.isRefreshingWeather
                        ) {
                            Task { await appState.refreshWeather(for: appState.selectedLocation) }
                        }

                        if let snapshot = appState.selectedWeatherSnapshot {
                            let now = Date()
                            let upcomingHours = snapshot.upcomingHours(now: now)
                            if !upcomingHours.isEmpty {
                                HourlyForecastView(
                                    hourly: upcomingHours,
                                    unit: appState.temperatureUnit,
                                    timeZone: snapshot.locationTimeZone,
                                    now: now
                                )
                            }

                            let upcomingDays = snapshot.upcomingDays(now: now)
                            if !upcomingDays.isEmpty {
                                DailyForecastView(
                                    daily: upcomingDays,
                                    unit: appState.temperatureUnit,
                                    timeZone: snapshot.locationTimeZone,
                                    now: now
                                )
                            }
                        }

                        if let snapshot = appState.selectedWeatherSnapshot {
                            MetricCardsGridView(
                                snapshot: snapshot,
                                unit: appState.temperatureUnit
                            )
                        }

                        dockSourceCard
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
                        "Active Static Icon: \($0.condition.summaryLabel) (pure monochrome weather shapes only)"
                    } ?? "Active Static Icon: Waiting for pinned location weather reading."
                )
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .overlay(AlternatingDottedBorder(cornerRadius: 12, lineWidth: 2))
    }
}
