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

enum ShortcutPolicy {
    /// Combinations reserved by macOS system menus or Nubilith's standard menu items.
    static func isReserved(_ binding: ShortcutBinding) -> Bool {
        guard binding.command else { return false }
        switch (binding.control, binding.option, binding.shift) {
        case (false, false, false): return "qwhmcvxza".contains(binding.key)
        case (false, false, true): return "zq345".contains(binding.key)
        case (false, true, false): return "hdmw".contains(binding.key)
        case (true, false, false): return "qf".contains(binding.key)
        default: return false
        }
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

    struct ResourceLink: Identifiable, Sendable {
        let title: String
        let url: String
        var id: String { url }
    }

    var links: [ResourceLink] {
        switch self {
        case .featuresAndUsage:
            return []
        case .legalAndLicenses:
            return [ResourceLink(title: "Documentation & Legal Pages", url: "https://crispvanelabs.com/nubilith")]
        case .privacyAndSecurity:
            return [
                ResourceLink(title: "Nubilith Privacy Policy", url: "https://crispvanelabs.com/nubilith/privacy"),
                ResourceLink(title: "Open-Meteo Terms & Privacy", url: "https://open-meteo.com/en/terms")
            ]
        case .reportAConcern:
            return [
                ResourceLink(title: "Support Page", url: "https://crispvanelabs.com/nubilith/support")
            ]
        case .thirdPartyNotices:
            return [
                ResourceLink(title: "Open-Meteo.com", url: "https://open-meteo.com/"),
                ResourceLink(title: "Creative Commons Attribution 4.0", url: "https://creativecommons.org/licenses/by/4.0/"),
                ResourceLink(title: "NASA Planetary Fact Sheets", url: "https://nssdc.gsfc.nasa.gov/planetary/factsheet/")
            ]
        }
    }

    var bodyText: String {
        switch self {
        case .featuresAndUsage:
            return """
            Nubilith displays weather forecasts for your Mac's current location or any manually entered suburb, neighbourhood, or city, country, and planet (defaulting to Earth), and updates its static monochrome weather-shape Dock icon while running.

            • Use the top-right gear button (or the Settings menu) to show or hide the Settings window.
            • Switch between Light mode, Dark mode, and Auto mode from Settings → Switch Light/Dark modes.
            • Closing the main window keeps Nubilith resident in the Dock; click the Dock icon or choose File → Show Main Window to reopen it.
            • Forecast hours, days, sunrise, and sunset use the local time of the location shown.
            • Forecasts may be inaccurate or delayed. Do not rely on Nubilith for safety-critical decisions; follow official warnings from your local meteorological service.
            """
        case .legalAndLicenses:
            return """
            Nubilith is a native macOS weather application developed by CrispVane Labs.

            • Trade Marks: CrispVane Labs claims "Nubilith", the Nubilith app icon, its static Dock weather illustrations, and "CrispVane Labs" as proprietary brand identifiers. This notice does not represent trademark registration.
            • Non-Affiliation: Nubilith is an independent application and is not affiliated with, sponsored by, or endorsed by Apple Inc., NASA, or Open-Meteo.
            • Apple, Mac, and macOS are trademarks of Apple Inc., registered in the U.S. and other countries and regions.
            """
        case .privacyAndSecurity:
            return """
            Nubilith has no user accounts, analytics, or advertising SDKs, and CrispVane Labs receives none of your data. It runs inside the Apple App Sandbox.

            • Forecasts: Approximate coordinates (rounded to ~1 km / two decimal places) are sent to Open-Meteo (or Apple Weather when entitled), which receives standard network metadata such as your IP address.
            • Place Search: The suburb/city and country you type for Earth lookups are sent to Open-Meteo's geocoding service.
            • Current Location (Optional): If you grant macOS Location Services permission, Apple's geocoder resolves your coarse position into a place label, and the last coarse fix (~1 km) is stored locally so forecasts refresh on relaunch.
            • Local Storage: Settings, saved locations, and window positions stay on your Mac. Removing a saved location deletes its local forecast cache.
            • Solar System Planets: Non-Earth planets use bundled NASA reference data and send zero network requests.
            """
        case .reportAConcern:
            return """
            To report a bug, accessibility issue, or security vulnerability, contact CrispVane Labs:

            • Support Email: support@crispvanelabs.com
            • Support Page: https://crispvanelabs.com/nubilith/support
            """
        case .thirdPartyNotices:
            return """
            Nubilith v0.1.0 bundles zero third-party compiled runtime libraries.

            • Open-Meteo: Weather, air-quality, and geocoding data attributed to Open-Meteo.com under CC BY 4.0 (separate API service terms and commercial usage plans apply).
            • Apple Weather: Shown with required Apple attribution only in builds signed with the WeatherKit entitlement.
            • NASA Planetary Fact Sheets (non-Earth planets): Public-domain atmospheric reference values, explicitly labeled as reference information rather than live terrestrial telemetry.
            """
        }
    }
}
