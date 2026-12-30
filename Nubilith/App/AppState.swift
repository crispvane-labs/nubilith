import AppKit
import Combine
import Foundation

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let appearanceMode = "nubilith.appearanceMode"
        static let launchAtLogin = "nubilith.launchAtLogin"
        static let temperatureUnit = "nubilith.temperatureUnit"
        static let refreshInterval = "nubilith.refreshInterval"
        static let showDockTemperature = "nubilith.showDockTemperature"
    }

    @Published var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: Keys.appearanceMode)
            applyAppearance()
            onMenuStateDidChange?()
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            loginItemStatusNotice = LoginItemManager.shared.setEnabled(launchAtLogin)
            onMenuStateDidChange?()
        }
    }

    @Published var temperatureUnit: TemperatureUnit {
        didSet {
            defaults.set(temperatureUnit.rawValue, forKey: Keys.temperatureUnit)
        }
    }

    @Published var refreshInterval: RefreshInterval {
        didSet {
            defaults.set(refreshInterval.rawValue, forKey: Keys.refreshInterval)
        }
    }

    @Published var showDockTemperature: Bool {
        didSet {
            defaults.set(showDockTemperature, forKey: Keys.showDockTemperature)
        }
    }

    @Published var isSettingsWindowVisible: Bool = false
    @Published var selectedHelpTopic: HelpTopic = .featuresAndUsage
    @Published var helpSearchQuery: String = ""
    @Published var loginItemStatusNotice: String?

    var onMenuStateDidChange: (() -> Void)?

    private init() {
        let savedAppearance = defaults.string(forKey: Keys.appearanceMode)
            .flatMap(AppearanceMode.init(rawValue:)) ?? .auto
        let savedLaunch = defaults.object(forKey: Keys.launchAtLogin) as? Bool
            ?? LoginItemManager.shared.isRegisteredWithSystem
        let savedUnit = defaults.string(forKey: Keys.temperatureUnit)
            .flatMap(TemperatureUnit.init(rawValue:)) ?? .celsius
        let savedRefresh = (defaults.object(forKey: Keys.refreshInterval) as? Int)
            .flatMap(RefreshInterval.init(rawValue:)) ?? .thirtyMinutes
        let savedDockTemp = defaults.object(forKey: Keys.showDockTemperature) as? Bool ?? true

        self.appearanceMode = savedAppearance
        self.launchAtLogin = savedLaunch
        self.temperatureUnit = savedUnit
        self.refreshInterval = savedRefresh
        self.showDockTemperature = savedDockTemp
    }

    func applyAppearance() {
        switch appearanceMode {
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        case .auto:
            NSApp.appearance = nil
        }
    }
}
