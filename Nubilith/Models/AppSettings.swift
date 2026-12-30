import AppKit
import Foundation

enum ShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case refreshWeather
    case addLocation
    case toggleSettings
    case showMainWindow
    case cycleAppearance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .refreshWeather: return "Refresh Weather"
        case .addLocation: return "Add Location"
        case .toggleSettings: return "Show / Hide Settings Window"
        case .showMainWindow: return "Show Main Window"
        case .cycleAppearance: return "Cycle Light / Dark / Auto Mode"
        }
    }
}

struct ShortcutBinding: Codable, Equatable, Sendable {
    let key: String
    let command: Bool
    let option: Bool
    let shift: Bool
    let control: Bool

    var displayString: String {
        var prefix = ""
        if control { prefix += "⌃" }
        if option { prefix += "⌥" }
        if shift { prefix += "⇧" }
        if command { prefix += "⌘" }
        return prefix + key.uppercased()
    }

    var modifierMask: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if command { flags.insert(.command) }
        if option { flags.insert(.option) }
        if shift { flags.insert(.shift) }
        if control { flags.insert(.control) }
        return flags
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case light
    case dark
    case auto

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light mode"
        case .dark: return "Dark mode"
        case .auto: return "Auto mode"
        }
    }
}

enum TemperatureUnit: String, CaseIterable, Identifiable, Codable, Sendable {
    case celsius
    case fahrenheit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .celsius: return "Celsius (°C)"
        case .fahrenheit: return "Fahrenheit (°F)"
        }
    }

    var symbol: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }
}

enum RefreshInterval: Int, CaseIterable, Identifiable, Codable, Sendable {
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case sixtyMinutes = 60
    case manualOnly = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .fifteenMinutes: return "Every 15 minutes"
        case .thirtyMinutes: return "Every 30 minutes"
        case .sixtyMinutes: return "Every 60 minutes"
        case .manualOnly: return "Manual only"
        }
    }
}

enum HelpTopic: String, CaseIterable, Identifiable, Sendable {
    case featuresAndUsage
    case legalAndLicenses
    case privacyAndSecurity
    case reportAConcern
    case thirdPartyNotices

    var id: String { rawValue }

    /// Alphabetically ordered Help topics below Search Help.
    static var alphabetical: [HelpTopic] {
        [
            .featuresAndUsage,
            .legalAndLicenses,
            .privacyAndSecurity,
            .reportAConcern,
            .thirdPartyNotices
        ]
    }

    var title: String {
        switch self {
        case .featuresAndUsage: return "Features and Usage guide"
        case .legalAndLicenses: return "Legal & Licenses"
        case .privacyAndSecurity: return "Privacy & Security"
        case .reportAConcern: return "Report a Concern"
        case .thirdPartyNotices: return "Third Party Notices & Consent"
        }
    }

    var bodyText: String {
        switch self {
        case .featuresAndUsage:
            return """
            Nubilith displays weather forecasts for your Mac's current location or any manually entered suburb, neighbourhood, or city, country, and planet (defaulting to Earth), and updates its static monochrome Dock icon while running.

            • Use the top-right gear button (or the Settings menu) to show or hide the Settings window.
            • Switch between Light mode, Dark mode, and Auto mode from Settings → Switch Light/Dark modes.
            • Closing the main window keeps Nubilith resident in the Dock; click the Dock icon or choose File → Show Main Window to reopen it.
            """
        case .legalAndLicenses:
            return """
            Nubilith is an original macOS weather application developed by CrispVane Labs.

            • Trademark Notice: "Nubilith", the Nubilith monochrome app icon, custom static Dock weather illustrations, and "CrispVane Labs" are reserved brand identifiers.
            • Documentation & Legal Pages: https://crispvanelabs.com/nubilith
            """
        case .privacyAndSecurity:
            return """
            Nubilith is designed as a zero-PII, local-first macOS application running under Apple App Sandbox.

            • No user accounts, analytics, or advertising SDKs are included.
            • Settings, saved locations, and window positions are stored strictly locally on your Mac.
            • Optional Location Services access uses coarse city/suburb-level accuracy only to fetch forecasts.
            • Privacy Policy: https://crispvanelabs.com/nubilith/privacy
            """
        case .reportAConcern:
            return """
            To report a bug, accessibility issue, or security vulnerability, contact CrispVane Labs:

            • Support Email: support@crispvanelabs.com
            • Support Page: https://crispvanelabs.com/nubilith/support
            """
        case .thirdPartyNotices:
            return """
            Nubilith v1.0 uses zero third-party compiled runtime libraries.

            • Open-Meteo (local development / non-commercial provider): Weather and geocoding data attributed to Open-Meteo.com under CC BY 4.0.
            • Apple WeatherKit (commercial / Mac App Store provider): When active, weather data is provided by Apple Weather with required attribution.
            • NASA Planetary Fact Sheet (non-Earth planets): Public-domain atmospheric reference data, explicitly labeled as reference information rather than live terrestrial telemetry.
            """
        }
    }
}
