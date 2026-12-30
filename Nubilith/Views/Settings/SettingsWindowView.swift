import SwiftUI

struct SettingsWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    let onCloseSettings: () -> Void

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Settings")
                    .font(MonochromeTypography.title)
                Spacer()
                MonochromeButton("Hide Settings") {
                    onCloseSettings()
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)

            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 20) {
                    appearanceSection
                    loginSection
                    shortcutSection
                    unitsAndRefreshSection
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Switch Light/Dark modes")
                .font(MonochromeTypography.headline)
            Text("Choose Light mode, Dark mode, or Auto mode (follows macOS appearance). Your choice is saved automatically.")
                .font(MonochromeTypography.body)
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
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var loginSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Launch App at Login")
                .font(MonochromeTypography.headline)
            Text("Synchronized bidirectionally with Settings → Launch App at Login in the macOS menu bar.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            MonochromeButton(
                "Launch App at Login",
                isSelected: appState.launchAtLogin
            ) {
                appState.launchAtLogin.toggle()
            }

            if let notice = appState.loginItemStatusNotice {
                Text(notice)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Shortcut Mapping")
                .font(MonochromeTypography.headline)
            Text("All custom app shortcut keys are unassigned by default. Interactive manual shortcut assignment will be completed in Feature 8.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            MonochromeButton("Shortcut Mapping (Unassigned by Default)") {
                // Interactive recorder wired in Feature 8.
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var unitsAndRefreshSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Temperature Units & Refresh Cadence")
                .font(MonochromeTypography.headline)

            HStack(spacing: 12) {
                ForEach(TemperatureUnit.allCases) { unit in
                    MonochromeButton(
                        unit.title,
                        isSelected: appState.temperatureUnit == unit
                    ) {
                        appState.temperatureUnit = unit
                    }
                }
            }

            MonochromeButton(
                "Show Temperature on Static Dock Icon",
                isSelected: appState.showDockTemperature
            ) {
                appState.showDockTemperature.toggle()
            }

            HStack(spacing: 12) {
                ForEach(RefreshInterval.allCases) { interval in
                    MonochromeButton(
                        interval.title,
                        isSelected: appState.refreshInterval == interval
                    ) {
                        appState.refreshInterval = interval
                    }
                }
            }

            Divider().overlay(palette.border)

            Text("Earth Weather Data Provider")
                .font(MonochromeTypography.bodyBold)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(WeatherProviderMode.allCases) { mode in
                    MonochromeButton(
                        mode.title,
                        isSelected: appState.weatherProviderMode == mode,
                        fillWidth: true
                    ) {
                        appState.weatherProviderMode = mode
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }
}
