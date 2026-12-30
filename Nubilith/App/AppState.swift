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
        static let weatherProviderMode = "nubilith.weatherProviderMode"
        static let shortcutBindings = "nubilith.shortcutBindings"
    }

    @Published var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: Keys.appearanceMode)
            applyAppearance()
            updateDockIcon()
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
            updateDockIcon()
        }
    }

    @Published var refreshInterval: RefreshInterval {
        didSet {
            defaults.set(refreshInterval.rawValue, forKey: Keys.refreshInterval)
            WeatherRefreshScheduler.shared.rescheduleTimer(interval: refreshInterval)
        }
    }

    @Published var showDockTemperature: Bool {
        didSet {
            defaults.set(showDockTemperature, forKey: Keys.showDockTemperature)
            updateDockIcon()
        }
    }

    @Published var weatherProviderMode: WeatherProviderMode {
        didSet {
            defaults.set(weatherProviderMode.rawValue, forKey: Keys.weatherProviderMode)
            Task { await refreshSelectedAndDockLocations() }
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
            Task { await refreshWeather(for: selectedLocation) }
        }
    }

    @Published var dockSourceLocationID: String {
        didSet {
            defaults.set(dockSourceLocationID, forKey: Keys.dockSourceLocationID)
            updateDockIcon()
            Task { await refreshWeather(for: dockSourceLocation) }
        }
    }

    @Published var shortcutBindings: [String: ShortcutBinding] {
        didSet {
            if let encoded = try? JSONEncoder().encode(shortcutBindings) {
                defaults.set(encoded, forKey: Keys.shortcutBindings)
            }
            onMenuStateDidChange?()
        }
    }

    @Published var snapshotsByLocationID: [String: WeatherSnapshot] = [:]
    @Published var weatherErrorsByLocationID: [String: String] = [:]
    @Published var isRefreshingWeather: Bool = false
    @Published var currentDockPreviewImage: NSImage?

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
        let savedProvider = defaults.string(forKey: Keys.weatherProviderMode)
            .flatMap(WeatherProviderMode.init(rawValue:)) ?? .openMeteo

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

        let decodedShortcuts: [String: ShortcutBinding]
        if let data = defaults.data(forKey: Keys.shortcutBindings),
           let loaded = try? JSONDecoder().decode([String: ShortcutBinding].self, from: data) {
            decodedShortcuts = loaded
        } else {
            // All custom shortcuts are unassigned by default.
            decodedShortcuts = [:]
        }

        self.appearanceMode = savedAppearance
        self.launchAtLogin = savedLaunch
        self.temperatureUnit = savedUnit
        self.refreshInterval = savedRefresh
        self.showDockTemperature = savedDockTemp
        self.weatherProviderMode = savedProvider
        self.savedLocations = decodedLocations
        self.selectedLocationID = loadedSelectedID
        self.dockSourceLocationID = loadedDockSourceID
        self.shortcutBindings = decodedShortcuts
    }

    func shortcutBinding(for action: ShortcutAction) -> ShortcutBinding? {
        shortcutBindings[action.rawValue]
    }

    func setShortcut(_ binding: ShortcutBinding?, for action: ShortcutAction) {
        if let binding {
            shortcutBindings[action.rawValue] = binding
        } else {
            shortcutBindings.removeValue(forKey: action.rawValue)
        }
    }

    func clearAllShortcuts() {
        shortcutBindings = [:]
    }

    func actionConflicting(with candidate: ShortcutBinding, excluding action: ShortcutAction) -> ShortcutAction? {
        for other in ShortcutAction.allCases where other != action {
            if shortcutBindings[other.rawValue] == candidate {
                return other
            }
        }
        return nil
    }

    func cycleAppearanceMode() {
        let all = AppearanceMode.allCases
        if let idx = all.firstIndex(of: appearanceMode) {
            appearanceMode = all[(idx + 1) % all.count]
        }
    }

    var selectedWeatherSnapshot: WeatherSnapshot? {
        snapshotsByLocationID[selectedLocation.id]
    }

    var dockSourceWeatherSnapshot: WeatherSnapshot? {
        snapshotsByLocationID[dockSourceLocation.id]
    }

    var selectedWeatherError: String? {
        weatherErrorsByLocationID[selectedLocation.id]
    }

    func startWeatherEngine() {
        LocationService.shared.onLocationUpdated = { [weak self] in
            guard let self else { return }
            Task { await self.refreshWeather(for: self.currentDeviceLocation) }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateDockIcon()
            }
        }
        WeatherRefreshScheduler.shared.start(interval: refreshInterval) { [weak self] in
            guard let self else { return }
            Task { await self.refreshSelectedAndDockLocations() }
        }
        updateDockIcon()
        Task {
            await loadCachedSnapshots()
            await refreshSelectedAndDockLocations()
        }
    }

    func effectiveIsDarkAppearance() -> Bool {
        switch appearanceMode {
        case .light:
            return false
        case .dark:
            return true
        case .auto:
            let match = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }

    func updateDockIcon() {
        let snapshot = dockSourceWeatherSnapshot
        let condition = snapshot?.condition ?? .offlineUnknown
        let tempText: String?
        if showDockTemperature, let snapshot {
            tempText = TemperatureFormatterHelper.formatted(
                snapshot.temperatureCelsius,
                unit: temperatureUnit,
                includeUnit: false
            )
        } else {
            tempText = nil
        }

        currentDockPreviewImage = DockIconRenderer.shared.applyToDock(
            condition: condition,
            temperatureText: tempText,
            isDark: effectiveIsDarkAppearance()
        )
    }

    func loadCachedSnapshots() async {
        for location in allLocations {
            if let cached = await WeatherCacheStore.shared.load(locationID: location.id) {
                snapshotsByLocationID[location.id] = cached
            }
        }
        updateDockIcon()
    }

    func refreshSelectedAndDockLocations() async {
        await refreshWeather(for: selectedLocation)
        if dockSourceLocation.id != selectedLocation.id {
            await refreshWeather(for: dockSourceLocation)
        }
    }

    func refreshWeather(for location: SavedLocation) async {
        isRefreshingWeather = true
        weatherErrorsByLocationID[location.id] = nil

        let provider: any WeatherDataProvider
        if location.kind == .planetaryReference {
            provider = PlanetaryReferenceProvider()
        } else {
            switch weatherProviderMode {
            case .openMeteo:
                provider = OpenMeteoProvider()
            case .weatherKit:
                provider = WeatherKitProvider()
            }
        }

        do {
            let snapshot = try await provider.fetchWeather(for: location)
            snapshotsByLocationID[location.id] = snapshot
            await WeatherCacheStore.shared.save(snapshot: snapshot)
        } catch {
            if let cached = await WeatherCacheStore.shared.load(locationID: location.id) {
                snapshotsByLocationID[location.id] = cached
                weatherErrorsByLocationID[location.id] = "\(error.localizedDescription) Showing last cached forecast."
            } else {
                weatherErrorsByLocationID[location.id] = error.localizedDescription
            }
        }

        isRefreshingWeather = false
        if location.id == dockSourceLocation.id {
            updateDockIcon()
        }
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
