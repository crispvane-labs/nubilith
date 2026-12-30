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

        return VStack(alignment: .leading, spacing: 12) {
            Text("Selected Location")
                .font(MonochromeTypography.headline)
                .fixedSize(horizontal: false, vertical: true)

            Text(active.displayTitle)
                .font(MonochromeTypography.title)
                .fixedSize(horizontal: false, vertical: true)

            Text(active.displaySubtitle)
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Text("Planet:")
                    .font(MonochromeTypography.bodyBold)
                Text(active.planet)
                    .font(MonochromeTypography.body)
            }

            if let lat = active.latitude, let lon = active.longitude {
                HStack(spacing: 12) {
                    Text("Approximate Coordinates:")
                        .font(MonochromeTypography.bodyBold)
                    Text(String(format: "%.2f°, %.2f°", lat, lon))
                        .font(MonochromeTypography.body)
                }
            } else if active.kind == .planetaryReference {
                Text("Planetary Reference Mode: NASA public-domain Solar System atmospheric reference data will be displayed in Feature 3 (explicitly labeled as reference data, not live Earth telemetry).")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Click Refresh Current Location in the sidebar to detect your Mac's approximate location, or add a manual location.")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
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

        return VStack(alignment: .leading, spacing: 10) {
            Text("Pinned Static Dock Icon Source")
                .font(MonochromeTypography.headline)
                .fixedSize(horizontal: false, vertical: true)

            Text("\(dockSource.displayTitle) (\(dockSource.planet))")
                .font(MonochromeTypography.bodyBold)
                .fixedSize(horizontal: false, vertical: true)

            Text("This pinned location is persisted locally and will drive Nubilith's live static monochrome Dock icon (Feature 4) even while you browse other saved locations.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)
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
