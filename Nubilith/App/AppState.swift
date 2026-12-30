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
        static let savedLocations = "nubilith.savedLocations"
        static let selectedLocationID = "nubilith.selectedLocationID"
        static let dockSourceLocationID = "nubilith.dockSourceLocationID"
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

    @Published var savedLocations: [SavedLocation] {
        didSet {
            if let encoded = try? JSONEncoder().encode(savedLocations) {
                defaults.set(encoded, forKey: Keys.savedLocations)
            }
        }
    }

    @Published var selectedLocationID: String {
        didSet {
            defaults.set(selectedLocationID, forKey: Keys.selectedLocationID)
        }
    }

    @Published var dockSourceLocationID: String {
        didSet {
            defaults.set(dockSourceLocationID, forKey: Keys.dockSourceLocationID)
        }
    }

    @Published var isSettingsWindowVisible: Bool = false
    @Published var isAddLocationSheetPresented: Bool = false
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

        let decodedLocations: [SavedLocation]
        if let data = defaults.data(forKey: Keys.savedLocations),
           let loaded = try? JSONDecoder().decode([SavedLocation].self, from: data) {
            decodedLocations = loaded
        } else {
            decodedLocations = []
        }

        let loadedSelectedID = defaults.string(forKey: Keys.selectedLocationID)
            ?? SavedLocation.currentDeviceID
        let loadedDockSourceID = defaults.string(forKey: Keys.dockSourceLocationID)
            ?? SavedLocation.currentDeviceID

        self.appearanceMode = savedAppearance
        self.launchAtLogin = savedLaunch
        self.temperatureUnit = savedUnit
        self.refreshInterval = savedRefresh
        self.showDockTemperature = savedDockTemp
        self.savedLocations = decodedLocations
        self.selectedLocationID = loadedSelectedID
        self.dockSourceLocationID = loadedDockSourceID
    }

    var currentDeviceLocation: SavedLocation {
        let svc = LocationService.shared
        return SavedLocation(
            id: SavedLocation.currentDeviceID,
            kind: .currentDevice,
            locality: svc.currentLocality,
            adminRegion: svc.currentAdminRegion,
            country: svc.currentCountry,
            planet: SolarSystemPlanet.earth.displayName,
            latitude: svc.currentLatitude,
            longitude: svc.currentLongitude
        )
    }

    var allLocations: [SavedLocation] {
        [currentDeviceLocation] + savedLocations
    }

    var selectedLocation: SavedLocation {
        allLocations.first(where: { $0.id == selectedLocationID }) ?? currentDeviceLocation
    }

    var dockSourceLocation: SavedLocation {
        allLocations.first(where: { $0.id == dockSourceLocationID }) ?? currentDeviceLocation
    }

    func addLocation(_ location: SavedLocation) {
        if let existing = savedLocations.first(where: {
            $0.kind == location.kind
                && $0.locality.lowercased() == location.locality.lowercased()
                && $0.country.lowercased() == location.country.lowercased()
                && $0.planet.lowercased() == location.planet.lowercased()
        }) {
            selectedLocationID = existing.id
            return
        }
        savedLocations.append(location)
        selectedLocationID = location.id
    }

    func removeLocation(id: String) {
        guard id != SavedLocation.currentDeviceID else { return }
        savedLocations.removeAll { $0.id == id }
        if selectedLocationID == id {
            selectedLocationID = SavedLocation.currentDeviceID
        }
        if dockSourceLocationID == id {
            dockSourceLocationID = SavedLocation.currentDeviceID
        }
    }

    func pinLocationToDock(id: String) {
        dockSourceLocationID = id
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
