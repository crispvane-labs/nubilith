import SwiftUI

struct MainWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    let onToggleSettings: () -> Void
    let onOpenHelpTopic: (HelpTopic) -> Void

    @State private var sampleTextboxValue: String = ""

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 20) {
                    statusCard
                    appearanceQuickControls
                    accessibilitySampleCard
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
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

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Feature 1 Shell Ready")
                .font(MonochromeTypography.headline)
                .fixedSize(horizontal: false, vertical: true)

            Text("This foundational shell verifies Nubilith's accessible monochrome Light/Dark/Auto theme, elderly-readable typography (>= 16 pt), 14-inch MacBook Pro default window sizing, multi-monitor window persistence, alphabetized menu bar, and resident Dock window reopen behavior.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Text("Active Appearance:")
                    .font(MonochromeTypography.bodyBold)
                Text(appState.appearanceMode.title)
                    .font(MonochromeTypography.body)
            }

            HStack(spacing: 12) {
                Text("Launch App at Login:")
                    .font(MonochromeTypography.bodyBold)
                Text(appState.launchAtLogin ? "Enabled" : "Disabled")
                    .font(MonochromeTypography.body)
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
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var accessibilitySampleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Monochrome Controls & Dotted-Border Verification")
                .font(MonochromeTypography.headline)
                .fixedSize(horizontal: false, vertical: true)

            Text("Verify high-contrast placeholder text (pure black in Light mode, pure white in Dark mode), alternating black-and-white dotted borders, and isolated Help windows.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            MonochromeTextField(
                placeholder: "High-contrast placeholder preview (Feature 2 adds Location & Planet entry)",
                text: $sampleTextboxValue,
                disableAutocomplete: true
            )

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
        .overlay(AlternatingDottedBorder(cornerRadius: 12, lineWidth: 2))
    }
}
